/**
 * PayPal Provider Adapter
 *
 * PayPal for subscriptions and account-based international payments.
 * Provides native recurring billing support.
 */

import { DatabaseManager } from '../db/index';
import { AppConfig } from '../config';
import { Router } from 'express';
import crypto from 'node:crypto';

interface PayPalTokenResponse {
  access_token: string;
  expires_in: number;
  [key: string]: unknown;
}

interface PayPalProduct {
  id: string;
  [key: string]: unknown;
}

interface PayPalProductListResponse {
  products?: PayPalProduct[];
  [key: string]: unknown;
}

interface PayPalPlan {
  id: string;
  [key: string]: unknown;
}

interface PayPalPlanListResponse {
  plans?: PayPalPlan[];
  [key: string]: unknown;
}

interface PayPalSubscription {
  id: string;
  status?: string;
  links?: Array<{ rel: string; href: string }>;
  billing_info?: {
    next_billing_time?: string;
    subscription_id?: string;
  };
  subscriber?: {
    email_address?: string;
  };
  plan_id?: string;
  [key: string]: unknown;
}

/**
 * PayPal API client for subscription management.
 */
export class PayPalClient {
  private config: AppConfig;
  private accessToken: string | null = null;
  private tokenExpiry: number = 0;

  constructor(config: AppConfig) {
    this.config = config;
  }

  public async getAccessToken(): Promise<string> {
    if (this.accessToken && Date.now() < this.tokenExpiry) {
      return this.accessToken;
    }

    const auth = Buffer.from(
      `${this.config.paypal.clientId}:${this.config.paypal.clientSecret}`
    ).toString('base64');

    const response = await fetch(`${this.config.paypal.apiBase}/v1/oauth2/token`, {
      method: 'POST',
      headers: {
        Authorization: `Basic ${auth}`,
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      body: 'grant_type=client_credentials',
    });

    if (!response.ok) {
      const errorBody = await response.text();
      throw new Error(`PayPal auth failed: ${response.status} ${errorBody}`);
    }

    const data: PayPalTokenResponse = (await response.json()) as PayPalTokenResponse;
    this.accessToken = data.access_token;
    // Expire 1 minute before actual expiry
    this.tokenExpiry = Date.now() + (data.expires_in - 60) * 1000;
    return this.accessToken;
  }

  async getOrCreateProduct(name: string): Promise<string> {
    const token = await this.getAccessToken();

    // Try to find existing product
    const listResponse = await fetch(
      `${this.config.paypal.apiBase}/v1/catalogs/products?name=${encodeURIComponent(name)}`,
      {
        headers: {
          Authorization: `Bearer ${token}`,
          'Content-Type': 'application/json',
        },
      }
    );

    if (listResponse.ok) {
      const listData: PayPalProductListResponse = (await listResponse.json()) as PayPalProductListResponse;
      if (listData.products && listData.products.length > 0) {
        return listData.products[0].id;
      }
    }

    // Create new product
    const createResponse = await fetch(
      `${this.config.paypal.apiBase}/v1/catalogs/products`,
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${token}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          name,
          description: 'r3mac Learner Hub subscription',
          type: 'SERVICE',
          category: 'SOFTWARE',
          image_url: 'https://r3mac.ai/logo.png',
          home_url: 'https://r3mac.ai',
        }),
      }
    );

    if (!createResponse.ok) {
      const errorBody = await createResponse.text();
      throw new Error(`PayPal product creation failed: ${createResponse.status} ${errorBody}`);
    }

    const data: PayPalProduct = (await createResponse.json()) as PayPalProduct;
    return data.id;
  }

  async getOrCreatePlan(
    productId: string,
    tier: string,
    amountZAR: number
  ): Promise<string> {
    const token = await this.getAccessToken();
    const planName = `r3mac-${tier}-monthly`;

    // Try to find existing plan
    const listResponse = await fetch(
      `${this.config.paypal.apiBase}/v1/billing/plans?product_id=${productId}`,
      {
        headers: {
          Authorization: `Bearer ${token}`,
          'Content-Type': 'application/json',
        },
      }
    );

    if (listResponse.ok) {
      const listData: PayPalPlanListResponse = (await listResponse.json()) as PayPalPlanListResponse;
      if (listData.plans && listData.plans.length > 0) {
        return listData.plans[0].id;
      }
    }

    // Create new plan
    const createResponse = await fetch(
      `${this.config.paypal.apiBase}/v1/billing/plans`,
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${token}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          product_id: productId,
          name: planName,
          description: `r3mac Learner Hub - ${tier} monthly subscription`,
          status: 'ACTIVE',
          billing_cycles: [
            {
              frequency: {
                interval_unit: 'MONTH',
                interval_count: 1,
              },
              tenure_type: 'REGULAR',
              sequence: 1,
              total_cycles: 0, // 0 = infinite
              pricing_scheme: {
                fixed_price: {
                  value: amountZAR.toFixed(2),
                  currency_code: 'ZAR',
                },
              },
            },
          ],
          payment_preferences: {
            auto_bill_outstanding: true,
            setup_fee: {
              value: '0.00',
              currency_code: 'ZAR',
            },
            setup_fee_failure_action: 'CANCEL',
            payment_failure_threshold: 3,
          },
        }),
      }
    );

    if (!createResponse.ok) {
      const errorBody = await createResponse.text();
      throw new Error(`PayPal plan creation failed: ${createResponse.status} ${errorBody}`);
    }

    const data: PayPalPlan = (await createResponse.json()) as PayPalPlan;
    return data.id;
  }

  async createSubscription(
    planId: string,
    customerEmail: string,
    returnUrl: string,
    cancelUrl: string
  ): Promise<{ approvalUrl: string; subscriptionId: string }> {
    const token = await this.getAccessToken();
    const requestId = crypto.randomBytes(16).toString('hex');

    const response = await fetch(
      `${this.config.paypal.apiBase}/v1/billing/subscriptions`,
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${token}`,
          'Content-Type': 'application/json',
          'PayPal-Request-Id': requestId, // idempotency
        },
        body: JSON.stringify({
          plan_id: planId,
          subscriber: {
            email_address: customerEmail,
          },
          application_context: {
            brand_name: 'r3mac Learner Hub',
            locale: 'en-ZA',
            shipping_preference: 'NO_SHIPPING',
            user_action: 'SUBSCRIBE_NOW',
            return_url: returnUrl,
            cancel_url: cancelUrl,
          },
        }),
      }
    );

    if (!response.ok) {
      const errorBody = await response.text();
      throw new Error(`PayPal subscription creation failed: ${response.status} ${errorBody}`);
    }

    const data: PayPalSubscription = (await response.json()) as PayPalSubscription;

    const approvalLink = data.links?.find(
      (link) => link.rel === 'approve'
    )?.href;

    return {
      approvalUrl: approvalLink || '',
      subscriptionId: data.id,
    };
  }

  async getSubscription(subscriptionId: string): Promise<PayPalSubscription> {
    const token = await this.getAccessToken();

    const response = await fetch(
      `${this.config.paypal.apiBase}/v1/billing/subscriptions/${subscriptionId}`,
      {
        headers: {
          Authorization: `Bearer ${token}`,
          'Content-Type': 'application/json',
        },
      }
    );

    if (!response.ok) {
      const errorBody = await response.text();
      throw new Error(`PayPal get subscription failed: ${response.status} ${errorBody}`);
    }

    return (await response.json()) as PayPalSubscription;
  }
}

/**
 * Verify PayPal webhook signature.
 * PayPal webhooks include transmission headers that must be verified
 * against PayPal's verification endpoint.
 */
export async function verifyPayPalWebhook(
  config: AppConfig,
  headers: Record<string, string | string[] | undefined>,
  rawBody: Buffer
): Promise<boolean> {
  const authHeader = headers['paypal-auth-algo'];
  const certUrl = headers['paypal-cert-url'];
  const transmissionId = headers['paypal-transmission-id'];
  const transmissionSig = headers['paypal-transmission-sig'];
  const transmissionTime = headers['paypal-transmission-time'];
  const webhookId = config.paypal.webhookId;

  if (!authHeader || !certUrl || !transmissionId || !transmissionSig || !transmissionTime || !webhookId) {
    return false;
  }

  const authAlgo = Array.isArray(authHeader) ? authHeader[0] : authHeader;
  const certUrlStr = Array.isArray(certUrl) ? certUrl[0] : certUrl;
  const transmissionIdStr = Array.isArray(transmissionId) ? transmissionId[0] : transmissionId;
  const transmissionSigStr = Array.isArray(transmissionSig) ? transmissionSig[0] : transmissionSig;
  const transmissionTimeStr = Array.isArray(transmissionTime) ? transmissionTime[0] : transmissionTime;

  const bodyHash = crypto.createHash('sha256').update(rawBody).digest('base64');

  const verificationPayload = {
    auth_algo: authAlgo,
    cert_url: certUrlStr,
    transmission_id: transmissionIdStr,
    transmission_sig: transmissionSigStr,
    transmission_time: transmissionTimeStr,
    webhook_id: webhookId,
    body_hash: bodyHash,
  };

  try {
    const client = new PayPalClient(config);
    const token = await client.getAccessToken();
    const response = await fetch(
      `${config.paypal.apiBase}/v1/notifications/verify-webhook-signature`,
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${token}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify(verificationPayload),
      }
    );

    if (!response.ok) {
      return false;
    }

    const data = await response.json() as { verification_status?: string };
    return data.verification_status === 'SUCCESS';
  } catch {
    return false;
  }
}

/**
 * Create a PayPal subscription for a tier.
 */
export async function createPayPalSubscription(
  config: AppConfig,
  tier: string,
  customerEmail: string
): Promise<{ approvalUrl: string; subscriptionId: string }> {
  if (!config.paypal.enabled) {
    throw new Error('PayPal is not configured');
  }

  const client = new PayPalClient(config);

  // Ensure product exists
  const productId = await client.getOrCreateProduct('r3mac-learner-hub');

  // Get ZAR amount for tier
  const amountZAR = getPayPalAmountZAR(tier);

  // Ensure plan exists
  const planId = await client.getOrCreatePlan(productId, tier, amountZAR);

  // Create subscription
  return client.createSubscription(
    planId,
    customerEmail,
    `${config.baseUrl}/api/billing/paypal/return`,
    `${config.baseUrl}/api/billing/paypal/cancel`
  );
}

/**
 * Get PayPal amount in ZAR for a tier.
 */
function getPayPalAmountZAR(tier: string): number {
  const tierAmounts: Record<string, number> = {
    student: 99.00,
    personal: 249.00,
    business: 499.00,
    agency: 1499.00,
  };
  return tierAmounts[tier] || 0;
}

/**
 * Create the PayPal webhook router.
 */
export function paypalRouter(db: DatabaseManager, config: AppConfig): Router {
  const router = Router();

  // POST /api/webhooks/paypal - PayPal webhook handler
  router.post('/', async (req, res) => {
    const isValid = await verifyPayPalWebhook(
      config,
      req.headers as Record<string, string>,
      req.body as Buffer
    );

    if (!isValid) {
      return res.status(401).json({ error: 'Invalid PayPal webhook signature' });
    }

    let event: any;
    try {
      event = JSON.parse(req.body.toString('utf-8'));
    } catch {
      return res.status(400).json({ error: 'Invalid JSON payload' });
    }

    const eventId = event.id;
    const eventType = event.event_type;

    if (!eventId) {
      return res.status(400).json({ error: 'Missing event ID' });
    }

    // Idempotency: reject duplicate events
    if (db.isWebhookEventProcessed('paypal', eventId)) {
      return res.status(200).json({ received: true, duplicate: true });
    }

    // Record the webhook event
    const recorded = db.recordWebhookEvent(
      'paypal',
      eventId,
      req.body.toString('utf-8')
    );
    if (!recorded) {
      return res.status(200).json({ received: true, duplicate: true });
    }

    try {
      const resource = event.resource || {};

      switch (eventType) {
        case 'BILLING.SUBSCRIPTION.ACTIVATED':
        case 'BILLING.SUBSCRIPTION.CREATED': {
          const subscriberEmail = resource.subscriber?.email_address;
          const subscriptionId = resource.id;
          const planId = resource.plan_id;
          const status = resource.status;

          if (!subscriberEmail || !subscriptionId) {
            return res.status(400).json({ error: 'Missing subscriber or subscription ID' });
          }

          const customer = db.findOrCreateCustomer(subscriberEmail);
          const tier = mapPayPalPlanToTier(planId) || 'student';

          const existingSub = db.getActiveSubscriptionByCustomer(customer.id);
          if (existingSub) {
            db.updateSubscription(existingSub.id, {
              status: status.toLowerCase() as any,
              tier: tier as any,
              provider: 'paypal',
              provider_subscription_id: subscriptionId,
              current_period_end: resource.billing_info?.next_billing_time || null,
            });
          } else {
            const newSub = db.createSubscription(customer.id, tier as any, 'paypal');
            db.updateSubscription(newSub.id, {
              status: status.toLowerCase() as any,
              provider_subscription_id: subscriptionId,
              current_period_end: resource.billing_info?.next_billing_time || null,
            });
          }

          console.log(`PayPal subscription activated: ${subscriberEmail} -> ${tier}`);
          break;
        }

        case 'BILLING.SUBSCRIPTION.PAYMENT': {
          const subscriptionId = resource.billing_info?.subscription_id || resource.id;
          const paymentStatus = (resource.status || 'COMPLETED').toUpperCase();
          const time = resource.time || resource.time_stamp;

          // Map PayPal payment status to a valid subscription status.
          // A successful payment keeps the subscription active; failed payments
          // mark it past_due. 'completed' is a payment status, not a subscription status.
          const subStatus = ['FAILED', 'DENIED', 'EXPIRED'].includes(paymentStatus)
            ? 'past_due'
            : 'active';

          // Find subscription by provider ID
          const sub = db.getSubscriptionByProviderId('paypal', subscriptionId);
          if (sub) {
            db.updateSubscription(sub.id, {
              status: subStatus as any,
              current_period_end: time || null,
            });
          }
          break;
        }

        case 'BILLING.SUBSCRIPTION.SUSPENDED':
        case 'BILLING.SUBSCRIPTION.CANCELLED': {
          const subscriptionId = resource.id || resource.billing_info?.subscription_id;
          const sub = db.getSubscriptionByProviderId('paypal', subscriptionId);
          if (sub) {
            db.updateSubscription(sub.id, {
              status: eventType.includes('CANCELLED') ? 'cancelled' : 'paused',
            });
          }
          break;
        }

        case 'BILLING.SUBSCRIPTION.EXPIRED': {
          const subscriptionId = resource.id;
          const sub = db.getSubscriptionByProviderId('paypal', subscriptionId);
          if (sub) {
            db.updateSubscription(sub.id, { status: 'expired' });
          }
          break;
        }

        default:
          console.log(`Unhandled PayPal event type: ${eventType}`);
      }

      return res.status(200).json({ received: true });
    } catch (error) {
      console.error('PayPal webhook processing error:', error);
      return res.status(500).json({ error: 'Internal server error' });
    }
  });

  return router;
}

/**
 * Map PayPal plan ID to internal tier.
 */
function mapPayPalPlanToTier(planId: string): string | null {
  const planToTier: Record<string, string> = {
    // These would be populated from actual PayPal plan IDs
    'r3mac-student-monthly': 'student',
    'r3mac-personal-monthly': 'personal',
    'r3mac-business-monthly': 'business',
    'r3mac-agency-monthly': 'agency',
  };
  return planToTier[planId] || null;
}
