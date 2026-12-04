/**
 * Paystack Webhook Handler - r3mac Control Plane
 * 
 * Handles Paystack payment webhooks for ZAR subscription tiers.
 * Verifies HMAC-SHA512 signatures, processes events idempotently,
 * and updates subscription state.
 * 
 * Security: Rate limiting per IP, HMAC-SHA512 signature verification,
 * idempotent event processing.
 */

import * as crypto from 'node:crypto';
import type { Request, Response } from 'express';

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
  agency: 149900,     // R1499.00
};

// In-memory event deduplication store (use Redis in production)
const processedEvents = new Set<string>();

// Rate limiting store: IP -> { count, resetTime }
// In production, use Redis with EXPIRE for distributed rate limiting
const rateLimitStore = new Map<string, { count: number; resetTime: number }>();

// Rate limit configuration
const RATE_LIMIT_WINDOW_MS = 60 * 1000; // 1 minute
const RATE_LIMIT_MAX_REQUESTS = 30;     // 30 requests per minute per IP

// Exported for testing: reset in-memory stores between tests
export function resetStoresForTesting() {
  processedEvents.clear();
  rateLimitStore.clear();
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
    // First request or window expired
    rateLimitStore.set(ip, { count: 1, resetTime: now + RATE_LIMIT_WINDOW_MS });
    return true;
  }

  if (record.count >= RATE_LIMIT_MAX_REQUESTS) {
    return false; // Rate limited
  }

  record.count++;
  return true;
}

/**
 * Verify Paystack webhook signature using HMAC-SHA512
 */
function verifySignature(secret: string, signature: string, rawBody: Buffer): boolean {
  const expected = crypto.createHmac('sha512', secret).update(rawBody).digest('hex');
  if (expected.length !== signature.length) {
    return false;
  }
  return crypto.timingSafeEqual(Buffer.from(expected), Buffer.from(signature));
}

/**
 * Extract tier from Paystack webhook event
 */
function resolveTier(event: any): 'student' | 'personal' | 'business' | 'agency' | undefined {
  const data = event.data ?? {};
  
  // Try plan code first
  const planCode: string | undefined = data.plan?.plan_code;
  if (planCode && PLAN_TO_TIER[planCode]) {
    return PLAN_TO_TIER[planCode];
  }
  
  // Fall back to custom metadata field
  const metaFields: Array<{ variable_name: string; value: string }> =
    data.metadata?.custom_fields ?? [];
  const metaTier = metaFields.find((f) => f.variable_name === 'r3mac_tier')?.value;
  if (metaTier && ['student', 'personal', 'business', 'agency'].includes(metaTier)) {
    return metaTier as 'student' | 'personal' | 'business' | 'agency';
  }
  
  return undefined;
}

/**
 * Paystack webhook handler
 * 
 * Handles payment events from Paystack and updates subscription state.
 * All events are idempotent - deduplicated by event ID.
 * Rate limited per IP to prevent abuse.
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

  // Verify HMAC-SHA512 signature
  if (!signature || !verifySignature(secret, signature, rawBody)) {
    console.warn('Invalid Paystack signature');
    return res.status(401).json({ error: 'Invalid signature' });
  }

  const event = req.body;
  const eventType: string = event.event;
  const eventId: string = event.event_id || event.id || '';

  // Idempotency: skip already-processed events
  if (processedEvents.has(eventId)) {
    console.log(`Duplicate event ignored: ${eventId}`);
    return res.status(200).json({ received: true, duplicate: true });
  }

  // Mark event as processed
  processedEvents.add(eventId);

  const data = event.data ?? {};
  const resolvedTier = resolveTier(event);
  const customerEmail: string | undefined = data.customer?.email;
  const reference: string | undefined = data.reference;
  const amount: number | undefined = data.amount; // in kobo

  console.log('Paystack webhook received:', {
    event: eventType,
    eventId,
    customerEmail,
    resolvedTier,
    reference,
    amount,
  });

  try {
    switch (eventType) {
      case 'charge.success':
        // Payment successful - activate or renew subscription
        if (resolvedTier && customerEmail) {
          console.log('Activate subscription:', {
            customerEmail,
            tier: resolvedTier,
            amountZAR: amount ? amount / 100 : undefined,
            reference,
          });
          // TODO: Update subscription in database
          // await db.subscriptions.upsert({ email: customerEmail, tier: resolvedTier, status: 'active' });
        }
        break;

      case 'subscription.create':
        // New subscription created
        if (resolvedTier && customerEmail) {
          console.log('Subscription created:', {
            customerEmail,
            tier: resolvedTier,
            reference,
          });
          // TODO: Create subscription record
        }
        break;

      case 'subscription.not_renew':
        // Subscription will not renew
        console.log('Subscription non-renewal:', {
          customerEmail,
          subscriptionCode: data.subscription?.subscription_code,
          reference,
        });
        // TODO: Mark subscription for non-renewal
        break;

      case 'subscription.disable':
        // Subscription disabled (cancelled)
        console.log('Subscription disabled:', {
          customerEmail,
          subscriptionCode: data.subscription?.subscription_code,
          reference,
        });
        // TODO: Mark subscription as cancelled
        break;

      case 'invoice.payment_failed':
        // Payment failed - mark as past_due
        console.log('Payment failed:', {
          customerEmail,
          subscriptionCode: data.subscription?.subscription_code,
          invoiceId: data.invoice?.id,
          reference,
        });
        // TODO: Mark subscription as past_due, start grace period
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
