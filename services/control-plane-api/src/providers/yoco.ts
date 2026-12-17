/**
 * Yoco Provider Adapter
 *
 * Yoco hosted checkout for card and instant EFT-style payments (ZAR).
 * Does NOT store card numbers or CVC values — all payment details are
 * handled by Yoco's hosted checkout.
 */

import { DatabaseManager } from '../db/index';
import { AppConfig } from '../config';
import { Router } from 'express';
import crypto from 'node:crypto';

interface YocoCheckoutResponse {
  id?: string;
  checkout_id?: string;
  checkout_url?: string;
  url?: string;
  [key: string]: unknown;
}

interface YocoEventData {
  customer?: { email?: string };
  email?: string;
  reference?: string;
  checkout_reference?: string;
  amount?: number;
  amount_in_cents?: number;
  tier?: string;
  metadata?: { tier?: string };
  [key: string]: unknown;
}

interface YocoEvent {
  id?: string;
  event_id?: string;
  type?: string;
  event_type?: string;
  data?: YocoEventData;
  [key: string]: unknown;
}

/**
 * Create a Yoco hosted checkout session.
 * The amount is always calculated server-side from configuration —
 * the client only provides a tier identifier.
 */
export async function createYocoCheckout(
  config: AppConfig,
  tier: string,
  reference: string
): Promise<{ checkoutUrl: string; checkoutId: string }> {
  if (!config.yoco.enabled) {
    throw new Error('Yoco is not configured');
  }

  // Look up expected ZAR amount from manifest-driven configuration
  const amountCents = getYocoAmountCents(tier);

  const payload = {
    reference,
    amount: amountCents, // in cents (ZAR)
    currency: 'ZAR',
    description: `r3mac Learner Hub - ${tier} subscription`,
    // Return URL where Yoco redirects after payment
    return_url: `${config.baseUrl}/api/billing/yoco/return`,
    // Cancel URL
    cancel_url: `${config.baseUrl}/api/billing/yoco/cancel`,
    // Metadata for tracking
    metadata: {
      tier,
      service: 'r3mac-learner-hub',
    },
  };

  const response = await fetch(`${config.yoco.apiBase}/checkout/sessions`, {
    method: 'POST',
    headers: {
      'Authorization': `Bearer ${config.yoco.secretKey}`,
      'Content-Type': 'application/json',
      'Idempotency-Key': reference,
    },
    body: JSON.stringify(payload),
  });

  if (!response.ok) {
    const errorBody = await response.text();
    throw new Error(`Yoco checkout creation failed: ${response.status} ${errorBody}`);
  }

  const data: YocoCheckoutResponse = (await response.json()) as YocoCheckoutResponse;

  return {
    checkoutUrl: (data.checkout_url || data.url || '') as string,
    checkoutId: (data.id || data.checkout_id || '') as string,
  };
}

/**
 * Verify Yoco webhook signature.
 * Yoco signs webhooks using HMAC-SHA256 with the webhook secret.
 */
export function verifyYocoSignature(
  secret: string,
  signature: string,
  rawBody: Buffer
): boolean {
  const expected = crypto
    .createHmac('sha256', secret)
    .update(rawBody)
    .digest('hex');

  if (expected.length !== signature.length) {
    return false;
  }

  return crypto.timingSafeEqual(Buffer.from(expected), Buffer.from(signature));
}

/**
 * Get Yoco amount in cents for a tier.
 * Amounts come from server-side configuration — never from the client.
 */
function getYocoAmountCents(tier: string): number {
  const tierAmounts: Record<string, number> = {
    student: 9900,      // R99.00
    personal: 24900,    // R249.00
    business: 49900,    // R499.00
    agency: 149900,     // R1,499.00
  };
  return tierAmounts[tier] || 0;
}

/**
 * Create the Yoco webhook router.
 */
export function yocoRouter(db: DatabaseManager, config: AppConfig): Router {
  const router = Router();

  // POST /api/webhooks/yoco - Yoco webhook handler
  router.post('/', async (req, res) => {
    const signature = req.header('x-yoco-signature') || req.header('X-Yoco-Signature');
    const rawBody = req.body as Buffer;

    if (!signature) {
      return res.status(401).json({ error: 'Missing Yoco signature' });
    }

    if (!verifyYocoSignature(config.yoco.webhookSecret, signature, rawBody)) {
      return res.status(401).json({ error: 'Invalid Yoco signature' });
    }

    let event: YocoEvent;
    try {
      event = JSON.parse(rawBody.toString('utf-8'));
    } catch {
      return res.status(400).json({ error: 'Invalid JSON payload' });
    }

    const eventId = event.id || event.event_id;
    const eventType = event.type || event.event_type;

    if (!eventId) {
      return res.status(400).json({ error: 'Missing event ID' });
    }

    // Idempotency: reject duplicate events
    if (db.isWebhookEventProcessed('yoco', eventId)) {
      return res.status(200).json({ received: true, duplicate: true });
    }

    // Record the webhook event
    const recorded = db.recordWebhookEvent('yoco', eventId, rawBody.toString('utf-8'));
    if (!recorded) {
      // Race condition — another process recorded it first
      return res.status(200).json({ received: true, duplicate: true });
    }

    try {
      switch (eventType) {
        case 'payment.success':
        case 'checkout.completed':
        case 'payment_completed': {
          // Extract customer and reference from event
          const data = event.data || event;
          const customerEmail = (data as YocoEventData).customer?.email || (data as YocoEventData).email;
          const reference = (data as YocoEventData).reference || (data as YocoEventData).checkout_reference;

          if (!customerEmail) {
            console.warn(`Yoco payment.success without customer email: ${eventId}`);
            return res.status(200).json({ received: true });
          }

          // Find or create customer
          const customer = db.findOrCreateCustomer(customerEmail);

          // Determine tier from reference or metadata
          const tier = (data as YocoEventData).metadata?.tier || (data as YocoEventData).tier || 'student';

          // Create or update subscription
          const existingSub = db.getActiveSubscriptionByCustomer(customer.id);
          if (existingSub) {
            db.updateSubscription(existingSub.id, {
              status: 'active',
              tier: tier as any,
              provider: 'yoco',
              provider_subscription_id: reference,
            });
          } else {
            const newSub = db.createSubscription(customer.id, tier as any, 'yoco');
            db.updateSubscription(newSub.id, {
              status: 'active',
              provider_subscription_id: reference,
            });
          }

          console.log(`Yoco subscription activated: ${customer.email} -> ${tier}`);
          break;
        }

        case 'payment.failed':
        case 'checkout.failed':
        case 'payment_failed': {
          const data = event.data || event;
          const customerEmail = (data as YocoEventData).customer?.email || (data as YocoEventData).email;
          if (customerEmail) {
            const customer = db.getCustomerByEmail(customerEmail);
            if (customer) {
              const sub = db.getActiveSubscriptionByCustomer(customer.id);
              if (sub) {
                db.updateSubscription(sub.id, { status: 'past_due' });
              }
            }
          }
          console.warn(`Yoco payment failed: ${eventId}`);
          break;
        }

        default:
          console.log(`Unhandled Yoco event type: ${eventType}`);
      }

      return res.status(200).json({ received: true });
    } catch (error) {
      console.error('Yoco webhook processing error:', error);
      return res.status(500).json({ error: 'Internal server error' });
    }
  });

  return router;
}
