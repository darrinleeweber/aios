/**
 * PayPal Provider Tests
 */

import {
  verifyPayPalWebhook,
  createPayPalSubscription,
  paypalRouter,
} from './paypal';
import { DatabaseManager } from '../db/index';
import { AppConfig } from '../config';
import express from 'express';
import request from 'supertest';

const testConfig: AppConfig = {
  port: 3000,
  baseUrl: 'http://localhost:3000',
  paystackSecretKey: 'sk_test_123',
  yoco: {
    enabled: false,
    sandbox: true,
    secretKey: '',
    webhookSecret: '',
    apiBase: 'https://api.yoco.com',
    checkoutBase: 'https://checkout.yoco.com',
  },
  paypal: {
    enabled: true,
    sandbox: true,
    clientId: 'test_client_id',
    clientSecret: 'test_client_secret',
    webhookId: 'wh_test_webhook_id',
    apiBase: 'https://api-m.sandbox.paypal.com',
  },
  databasePath: ':memory:',
};

const okResponse = (data: any) => ({
  ok: true,
  status: 200,
  json: async () => data,
});
const errResponse = (status: number, text: string) => ({
  ok: false,
  status,
  text: async () => text,
});

const fullHeaders = {
  'paypal-auth-algo': 'SHA256withRSA',
  'paypal-cert-url': 'https://api.paypal.com/cert.pem',
  'paypal-transmission-id': 'trans_123',
  'paypal-transmission-sig': 'sig_123',
  'paypal-transmission-time': '2026-01-01T00:00:00Z',
};

describe('verifyPayPalWebhook', () => {
  const originalFetch = global.fetch;

  afterEach(() => {
    global.fetch = originalFetch;
  });

  it('should return false when headers are missing', async () => {
    const result = await verifyPayPalWebhook(testConfig, {} as any, Buffer.from('{}'));
    expect(result).toBe(false);
  });

  it('should return false when webhook ID is missing', async () => {
    const noId = { ...testConfig, paypal: { ...testConfig.paypal, webhookId: '' } };
    const result = await verifyPayPalWebhook(noId, fullHeaders as any, Buffer.from('{}'));
    expect(result).toBe(false);
  });

  it('should handle array-valued headers', async () => {
    global.fetch = jest.fn()
      .mockResolvedValueOnce(okResponse({ access_token: 'tok', expires_in: 3600 }))
      .mockResolvedValueOnce(okResponse({ verification_status: 'SUCCESS' }));
    const arrayHeaders: any = {
      'paypal-auth-algo': ['SHA256withRSA'],
      'paypal-cert-url': ['https://api.paypal.com/cert.pem'],
      'paypal-transmission-id': ['trans_123'],
      'paypal-transmission-sig': ['sig_123'],
      'paypal-transmission-time': ['2026-01-01T00:00:00Z'],
    };
    const result = await verifyPayPalWebhook(testConfig, arrayHeaders, Buffer.from('{}'));
    expect(result).toBe(true);
  });

  it('should return true for SUCCESS verification status', async () => {
    global.fetch = jest.fn()
      .mockResolvedValueOnce(okResponse({ access_token: 'tok', expires_in: 3600 }))
      .mockResolvedValueOnce(okResponse({ verification_status: 'SUCCESS' }));
    const result = await verifyPayPalWebhook(testConfig, fullHeaders as any, Buffer.from('{}'));
    expect(result).toBe(true);
  });

  it('should return false for FAILED verification status', async () => {
    global.fetch = jest.fn()
      .mockResolvedValueOnce(okResponse({ access_token: 'tok', expires_in: 3600 }))
      .mockResolvedValueOnce(okResponse({ verification_status: 'FAILURE' }));
    const result = await verifyPayPalWebhook(testConfig, fullHeaders as any, Buffer.from('{}'));
    expect(result).toBe(false);
  });

  it('should return false when verification endpoint returns error', async () => {
    global.fetch = jest.fn()
      .mockResolvedValueOnce(okResponse({ access_token: 'tok', expires_in: 3600 }))
      .mockResolvedValueOnce(errResponse(500, 'server error'));
    const result = await verifyPayPalWebhook(testConfig, fullHeaders as any, Buffer.from('{}'));
    expect(result).toBe(false);
  });

  it('should return false when token request fails', async () => {
    global.fetch = jest.fn().mockResolvedValue(errResponse(401, 'unauthorized'));
    const result = await verifyPayPalWebhook(testConfig, fullHeaders as any, Buffer.from('{}'));
    expect(result).toBe(false);
  });
});

describe('createPayPalSubscription', () => {
  const originalFetch = global.fetch;

  afterEach(() => {
    global.fetch = originalFetch;
  });

  it('should throw when PayPal is not configured', async () => {
    const disabled = { ...testConfig, paypal: { ...testConfig.paypal, enabled: false } };
    await expect(createPayPalSubscription(disabled, 'personal', 'a@b.com'))
      .rejects.toThrow('PayPal is not configured');
  });

  it('should create subscription with existing product and plan', async () => {
    global.fetch = jest.fn()
      .mockResolvedValueOnce(okResponse({ access_token: 'tok', expires_in: 3600 }))
      .mockResolvedValueOnce(okResponse({ products: [{ id: 'prod_1' }] }))
      .mockResolvedValueOnce(okResponse({ plans: [{ id: 'plan_1' }] }))
      .mockResolvedValueOnce(okResponse({
        id: 'sub_1',
        links: [{ rel: 'approve', href: 'https://paypal.com/approve' }],
      }));

    const result = await createPayPalSubscription(testConfig, 'personal', 'a@b.com');
    expect(result.subscriptionId).toBe('sub_1');
    expect(result.approvalUrl).toBe('https://paypal.com/approve');
  });

  it('should create product and plan when none exist', async () => {
    global.fetch = jest.fn()
      .mockResolvedValueOnce(okResponse({ access_token: 'tok', expires_in: 3600 }))
      .mockResolvedValueOnce(okResponse({ products: [] }))
      .mockResolvedValueOnce(okResponse({ id: 'prod_new' }))
      .mockResolvedValueOnce(okResponse({ plans: [] }))
      .mockResolvedValueOnce(okResponse({ id: 'plan_new' }))
      .mockResolvedValueOnce(okResponse({
        id: 'sub_2',
        links: [{ rel: 'approve', href: 'https://paypal.com/approve2' }],
      }));

    const result = await createPayPalSubscription(testConfig, 'business', 'a@b.com');
    expect(result.subscriptionId).toBe('sub_2');
    expect(result.approvalUrl).toBe('https://paypal.com/approve2');
  });

  it('should use empty approval URL when no approve link', async () => {
    global.fetch = jest.fn()
      .mockResolvedValueOnce(okResponse({ access_token: 'tok', expires_in: 3600 }))
      .mockResolvedValueOnce(okResponse({ products: [{ id: 'prod_1' }] }))
      .mockResolvedValueOnce(okResponse({ plans: [{ id: 'plan_1' }] }))
      .mockResolvedValueOnce(okResponse({ id: 'sub_3', links: [] }));

    const result = await createPayPalSubscription(testConfig, 'personal', 'a@b.com');
    expect(result.approvalUrl).toBe('');
  });

  it('should throw when product creation fails', async () => {
    global.fetch = jest.fn()
      .mockResolvedValueOnce(okResponse({ access_token: 'tok', expires_in: 3600 }))
      .mockResolvedValueOnce(okResponse({ products: [] }))
      .mockResolvedValueOnce(errResponse(400, 'bad request'));
    await expect(createPayPalSubscription(testConfig, 'personal', 'a@b.com'))
      .rejects.toThrow('PayPal product creation failed');
  });

  it('should throw when plan creation fails', async () => {
    global.fetch = jest.fn()
      .mockResolvedValueOnce(okResponse({ access_token: 'tok', expires_in: 3600 }))
      .mockResolvedValueOnce(okResponse({ products: [{ id: 'prod_1' }] }))
      .mockResolvedValueOnce(okResponse({ plans: [] }))
      .mockResolvedValueOnce(errResponse(400, 'bad request'));
    await expect(createPayPalSubscription(testConfig, 'personal', 'a@b.com'))
      .rejects.toThrow('PayPal plan creation failed');
  });
});

describe('paypalRouter', () => {
  let db: DatabaseManager;
  let app: express.Express;
  const originalFetch = global.fetch;

  beforeEach(() => {
    db = new DatabaseManager(':memory:');
    app = express();
    app.use(express.raw({ type: '*/*' }));
    app.use('/api/webhooks/paypal', paypalRouter(db, testConfig));
    // Mock verification: always return token for auth, SUCCESS for verification
    // (implementation-based mock so repeated requests work)
    global.fetch = jest.fn().mockImplementation((url: string) => {
      if (String(url).includes('/v1/oauth2/token')) {
        return Promise.resolve(okResponse({ access_token: 'tok', expires_in: 3600 }));
      }
      if (String(url).includes('/verify-webhook-signature')) {
        return Promise.resolve(okResponse({ verification_status: 'SUCCESS' }));
      }
      return Promise.resolve(okResponse({}));
    });
  });

  afterEach(() => {
    global.fetch = originalFetch;
    db.close();
  });

  function sendEvent(event: any) {
    return request(app)
      .post('/api/webhooks/paypal')
      .set('Content-Type', 'application/json')
      .set(fullHeaders)
      .send(JSON.stringify(event));
  }

  it('should activate subscription on BILLING.SUBSCRIPTION.ACTIVATED', async () => {
    const res = await sendEvent({
      id: 'evt_paypal_1',
      event_type: 'BILLING.SUBSCRIPTION.ACTIVATED',
      resource: {
        id: 'sub_paypal_1',
        plan_id: 'r3mac-personal-monthly',
        status: 'ACTIVE',
        subscriber: { email_address: 'paypal@test.com' },
        billing_info: { next_billing_time: '2026-02-01T00:00:00Z' },
      },
    });
    expect(res.status).toBe(200);
    const customer = db.getCustomerByEmail('paypal@test.com');
    expect(customer).not.toBeNull();
    const sub = db.getSubscriptionById(db.getActiveSubscriptionByCustomer(customer!.id)!.id);
    expect(sub?.tier).toBe('personal');
    expect(sub?.status).toBe('active');
    expect(sub?.provider).toBe('paypal');
  });

  it('should return 400 when subscriber email missing', async () => {
    const res = await sendEvent({
      id: 'evt_paypal_2',
      event_type: 'BILLING.SUBSCRIPTION.CREATED',
      resource: { id: 'sub_x', plan_id: 'r3mac-student-monthly', status: 'ACTIVE' },
    });
    expect(res.status).toBe(400);
  });

  it('should update subscription on BILLING.SUBSCRIPTION.PAYMENT', async () => {
    const customer = db.findOrCreateCustomer('paypal@test.com');
    const sub = db.createSubscription(customer.id, 'student', 'paypal');
    db.updateSubscription(sub.id, {
      status: 'active',
      provider_subscription_id: 'sub_pay_1',
    });
    const res = await sendEvent({
      id: 'evt_paypal_3',
      event_type: 'BILLING.SUBSCRIPTION.PAYMENT',
      resource: {
        billing_info: { subscription_id: 'sub_pay_1' },
        status: 'COMPLETED',
        time: '2026-01-15T00:00:00Z',
      },
    });
    expect(res.status).toBe(200);
    const updated = db.getSubscriptionById(sub.id);
    expect(updated?.status).toBe('active');
  });

  it('should cancel subscription on BILLING.SUBSCRIPTION.CANCELLED', async () => {
    const customer = db.findOrCreateCustomer('paypal@test.com');
    const sub = db.createSubscription(customer.id, 'student', 'paypal');
    db.updateSubscription(sub.id, { status: 'active', provider_subscription_id: 'sub_cancel' });
    const res = await sendEvent({
      id: 'evt_paypal_4',
      event_type: 'BILLING.SUBSCRIPTION.CANCELLED',
      resource: { id: 'sub_cancel' },
    });
    expect(res.status).toBe(200);
    expect(db.getSubscriptionById(sub.id)?.status).toBe('cancelled');
  });

  it('should pause subscription on BILLING.SUBSCRIPTION.SUSPENDED', async () => {
    const customer = db.findOrCreateCustomer('paypal@test.com');
    const sub = db.createSubscription(customer.id, 'student', 'paypal');
    db.updateSubscription(sub.id, { status: 'active', provider_subscription_id: 'sub_susp' });
    const res = await sendEvent({
      id: 'evt_paypal_5',
      event_type: 'BILLING.SUBSCRIPTION.SUSPENDED',
      resource: { id: 'sub_susp' },
    });
    expect(res.status).toBe(200);
    expect(db.getSubscriptionById(sub.id)?.status).toBe('paused');
  });

  it('should expire subscription on BILLING.SUBSCRIPTION.EXPIRED', async () => {
    const customer = db.findOrCreateCustomer('paypal@test.com');
    const sub = db.createSubscription(customer.id, 'student', 'paypal');
    db.updateSubscription(sub.id, { status: 'active', provider_subscription_id: 'sub_exp' });
    const res = await sendEvent({
      id: 'evt_paypal_6',
      event_type: 'BILLING.SUBSCRIPTION.EXPIRED',
      resource: { id: 'sub_exp' },
    });
    expect(res.status).toBe(200);
    expect(db.getSubscriptionById(sub.id)?.status).toBe('expired');
  });

  it('should handle unknown event types', async () => {
    const res = await sendEvent({ id: 'evt_paypal_7', event_type: 'UNKNOWN.EVENT', resource: {} });
    expect(res.status).toBe(200);
  });

  it('should return 400 for missing event ID', async () => {
    const res = await sendEvent({ event_type: 'UNKNOWN.EVENT', resource: {} });
    expect(res.status).toBe(400);
  });

  it('should return duplicate for repeated event ID', async () => {
    const event = { id: 'evt_dup_paypal', event_type: 'UNKNOWN.EVENT', resource: {} };
    await sendEvent(event);
    const res = await sendEvent(event);
    expect(res.status).toBe(200);
    expect(res.body.duplicate).toBe(true);
  });
});
