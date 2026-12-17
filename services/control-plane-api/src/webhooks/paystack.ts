/**
 * Paystack Webhook Handler - r3mac Control Plane
 *
 * Handles Paystack payment webhooks for ZAR subscription tiers.
 * Verifies HMAC-SHA512 signatures, processes events idempotently,
 * and persists subscription state in SQLite.
 *
 * Security: Rate limiting per IP, HMAC-SHA512 signature verification,
 * idempotent event processing via persistent webhook-event records.
 */

import * as crypto from 'node:crypto';
import type { Request, Response } from 'express';
import { DatabaseManager } from '../db/index';

// Tier mapping from Paystack plan codes to r3mac tiers
const PLAN_TO_TIER: Record<string, 'student' | 'personal' | 'business' | 'agency'> = {
  PLN_REPLACE_STUDENT: 'student',
  PLN_REPLACE_PERSONAL: 'personal',
  PLN_REPLACE_BUSINESS: 'business',
  PLN_REPLACE_AGENCY: 'agency',
};

// Tier pricing in ZAR (kobo for Paystack - amounts in smallest currency unit)
const TIER_PRICES_ZAR: Record<string, number> = {
  student: 9900,      // R99.00
  personal: 24900,    // R249.00
  business: 49900,    // R499.00
  agency: 149900,     // R1,499.00
};

// Rate limiting store: IP -> { count, resetTime }
// Ephemeral by design — resets on restart is acceptable for rate limiting.
const rateLimitStore = new Map<string, { count: number; resetTime: number }>();

// Rate limit configuration
const RATE_LIMIT_WINDOW_MS = 60 * 1000; // 1 minute
const RATE_LIMIT_MAX_REQUESTS = 30;     // 30 requests per minute per IP

// Lazy-initialized database. Keeping this lazy avoids opening a DB handle at
// module load time in test contexts where the data directory may not exist.
let dbInstance: DatabaseManager | null = null;

function getDb(): DatabaseManager {
  if (!dbInstance) {
    const dbPath = process.env.DATABASE_PATH || './data/r3mac-control-plane.db';
    dbInstance = new DatabaseManager(dbPath);
  }
  return dbInstance;
}

// Exported for testing: resets rate-limit state and clears Paystack webhook
// event records so the same event IDs can be reprocessed across tests.
export function resetStoresForTesting() {
  rateLimitStore.clear();
  try {
    getDb().getDb().prepare(`DELETE FROM webhook_events WHERE provider = 'paystack'`).run();
  } catch {
    // Table may not exist in some test contexts — safe to ignore.
  }
}

/**
 * Get client IP address from request, handling proxies.
 */
function getClientIP(req: Request): string {
  const forwarded = req.headers['x-forwarded-for'];
  if (Array.isArray(forwarded)) {
    return forwarded[0];
  }
  if (typeof forwarded === 'string') {
    return forwarded.split(',')[0].trim();
  }
  return req.socket?.remoteAddress || 'unknown';
}

/**
 * Check and enforce rate limit. Returns true if request is allowed.
 */
function checkRateLimit(ip: string): boolean {
  const now = Date.now();
  const record = rateLimitStore.get(ip);

  if (!record || now > record.resetTime) {
    rateLimitStore.set(ip, { count: 1, resetTime: now + RATE_LIMIT_WINDOW_MS });
    return true;
  }

  if (record.count >= RATE_LIMIT_MAX_REQUESTS) {
    return false;
  }

  record.count++;
  return true;
}

/**
 * Verify Paystack webhook signature using HMAC-SHA512 with constant-time compare.
 */
function verifySignature(secret: string, signature: string, rawBody: Buffer): boolean {
  const expected = crypto.createHmac('sha512', secret).update(rawBody).digest('hex');
  if (expected.length !== signature.length) {
    return false;
  }
  return crypto.timingSafeEqual(Buffer.from(expected), Buffer.from(signature));
}

/**
 * Extract tier from Paystack webhook event (plan code first, then metadata).
 */
function resolveTier(event: any): 'student' | 'personal' | 'business' | 'agency' | undefined {
  const data = event.data ?? {};

  const planCode: string | undefined = data.plan?.plan_code;
  if (planCode && PLAN_TO_TIER[planCode]) {
    return PLAN_TO_TIER[planCode];
  }

  const metaFields: Array<{ variable_name: string; value: string }> =
    data.metadata?.custom_fields ?? [];
  const metaTier = metaFields.find((f) => f.variable_name === 'r3mac_tier')?.value;
  if (metaTier && ['student', 'personal', 'business', 'agency'].includes(metaTier)) {
    return metaTier as 'student' | 'personal' | 'business' | 'agency';
  }

  return undefined;
}

/**
 * Activate or renew a subscription. Uses the ID returned by createSubscription
 * directly — a newly created subscription has status 'pending' and would not be
 * found by getActiveSubscriptionByCustomer().
 */
function activateSubscription(
  db: DatabaseManager,
  email: string,
  tier: 'student' | 'personal' | 'business' | 'agency',
  reference: string | undefined,
  paidAt: string | undefined
): void {
  const customer = db.findOrCreateCustomer(email, undefined);
  const existingSub = db.getActiveSubscriptionByCustomer(customer.id);
  if (existingSub) {
    db.updateSubscription(existingSub.id, {
      status: 'active',
      tier,
      provider: 'paystack',
      provider_subscription_id: reference,
      current_period_end: paidAt || null,
    });
  } else {
    const newSub = db.createSubscription(customer.id, tier, 'paystack');
    db.updateSubscription(newSub.id, {
      status: 'active',
      provider_subscription_id: reference,
      current_period_end: paidAt || null,
    });
  }
}

/**
 * Update a customer's active subscription by email.
 */
function updateSubscriptionByEmail(
  db: DatabaseManager,
  email: string,
  updates: { status?: 'cancelled' | 'past_due'; cancel_at_period_end?: number }
): void {
  const customer = db.getCustomerByEmail(email);
  if (!customer) return;
  const sub = db.getActiveSubscriptionByCustomer(customer.id);
  if (sub) {
    db.updateSubscription(sub.id, {
      status: updates.status,
      cancel_at_period_end: updates.cancel_at_period_end ?? 0,
    });
  }
}

/**
 * Paystack webhook handler.
 */
export async function handlePaystackWebhook(req: Request, res: Response) {
  // Rate limiting check
  const clientIP = getClientIP(req);
  if (!checkRateLimit(clientIP)) {
    console.warn(`Rate limit exceeded for IP: ${clientIP}`);
    return res.status(429).json({ error: 'Too many requests' });
  }

  const secret = process.env.PAYSTACK_SECRET_KEY;
  if (!secret) {
    console.error('PAYSTACK_SECRET_KEY not configured');
    return res.status(500).json({ error: 'Server configuration error' });
  }

  const signature = req.header('x-paystack-signature');
  const rawBody = (req as Request & { rawBody?: Buffer }).rawBody ?? Buffer.from(JSON.stringify(req.body));

  if (!signature || !verifySignature(secret, signature, rawBody)) {
    console.warn('Invalid Paystack signature');
    return res.status(401).json({ error: 'Invalid signature' });
  }

  const event = req.body;
  const eventType: string = event.event;
  const eventId: string = event.event_id || event.id || '';

  // Idempotency: persistent dedup via the webhook_events table
  let db: DatabaseManager;
  try {
    db = getDb();
    if (db.isWebhookEventProcessed('paystack', eventId)) {
      console.log(`Duplicate event ignored: ${eventId}`);
      return res.status(200).json({ received: true, duplicate: true });
    }
    if (!db.recordWebhookEvent('paystack', eventId, JSON.stringify(event))) {
      // Another process recorded the same event concurrently.
      return res.status(200).json({ received: true, duplicate: true });
    }
  } catch (dbError) {
    console.error('Database error during webhook dedup:', dbError);
    return res.status(500).json({ error: 'Database error' });
  }

  const data = event.data ?? {};
  const resolvedTier = resolveTier(event);
  const customerEmail: string | undefined = data.customer?.email;
  const reference: string | undefined = data.reference;
  const paidAt: string | undefined = data.paid_at;
  const amount: number | undefined = data.amount; // in kobo

  console.log('Paystack webhook received:', {
    event: eventType, eventId, customerEmail, resolvedTier, reference, amount,
  });

  try {
    switch (eventType) {
      case 'charge.success':
        if (resolvedTier && customerEmail) {
          console.log('Activate subscription:', {
            customerEmail, tier: resolvedTier,
            amountZAR: amount ? amount / 100 : undefined, reference,
          });
          activateSubscription(db, customerEmail, resolvedTier, reference, paidAt);
        }
        break;

      case 'subscription.create':
        if (resolvedTier && customerEmail) {
          console.log('Subscription created:', { customerEmail, tier: resolvedTier, reference });
          activateSubscription(db, customerEmail, resolvedTier, reference, paidAt);
        }
        break;

      case 'subscription.not_renew':
        console.log('Subscription non-renewal:', {
          customerEmail, subscriptionCode: data.subscription?.subscription_code, reference,
        });
        if (customerEmail) {
          updateSubscriptionByEmail(db, customerEmail, {
            status: 'cancelled', cancel_at_period_end: 1,
          });
        }
        break;

      case 'subscription.disable':
        console.log('Subscription disabled:', {
          customerEmail, subscriptionCode: data.subscription?.subscription_code, reference,
        });
        if (customerEmail) {
          updateSubscriptionByEmail(db, customerEmail, { status: 'cancelled' });
        }
        break;

      case 'invoice.payment_failed':
        console.log('Payment failed:', {
          customerEmail, subscriptionCode: data.subscription?.subscription_code,
          invoiceId: data.invoice?.id, reference,
        });
        if (customerEmail) {
          updateSubscriptionByEmail(db, customerEmail, { status: 'past_due' });
        }
        break;

      default:
        console.log(`Unhandled event type: ${eventType}`);
        break;
    }

    return res.status(200).json({ received: true });
  } catch (error) {
    console.error('Webhook processing error:', error);
    return res.status(500).json({ error: 'Internal server error' });
  }
}

export default handlePaystackWebhook;
