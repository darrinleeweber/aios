/**
 * Yoco Provider Tests
 */

import { verifyYocoSignature, createYocoCheckout, yocoRouter } from './yoco';
import { DatabaseManager } from '../db/index';
import { AppConfig } from '../config';
import crypto from 'node:crypto';
import express from 'express';
import request from 'supertest';

const testConfig: AppConfig = {
  port: 3000,
  baseUrl: 'http://localhost:3000',
  paystackSecretKey: 'sk_test_123',
  yoco: {
    enabled: true,
    sandbox: true,
    secretKey: 'sk_live_test',
    webhookSecret: 'whsec_test_secret',
    apiBase: 'https://api.yoco.com',
    checkoutBase: 'https://checkout.yoco.com',
  },
  paypal: {
    enabled: false,
    sandbox: true,
    clientId: '',
    clientSecret: '',
    webhookId: '',
    apiBase: 'https://api-m.sandbox.paypal.com',
  },
  databasePath: ':memory:',
};

describe('verifyYocoSignature', () => {
  const secret = 'whsec_test_secret';

  it('should return true for valid signature', () => {
    const payload = Buffer.from('{"test":true}');
    const expected = crypto.createHmac('sha256', secret).update(payload).digest('hex');
    expect(verifyYocoSignature(secret, expected, payload)).toBe(true);
  });

  it('should return false for invalid signature', () => {
    const payload = Buffer.from('{"test":true}');
    expect(verifyYocoSignature(secret, 'invalid_signature', payload)).toBe(false);
  });

  it('should return false when signature length differs', () => {
    const payload = Buffer.from('{"test":true}');
    expect(verifyYocoSignature(secret, 'short', payload)).toBe(false);
  });

  it('should return false for empty signature', () => {
    const payload = Buffer.from('{"test":true}');
    expect(verifyYocoSignature(secret, '', payload)).toBe(false);
  });
});

describe('createYocoCheckout', () => {
  const originalFetch = global.fetch;

  afterEach(() => {
    global.fetch = originalFetch;
  });

  it('should throw when Yoco is not configured', async () => {
    const disabled = { ...testConfig, yoco: { ...testConfig.yoco, enabled: false } };
    await expect(createYocoCheckout(disabled, 'personal', 'ref_1'))
      .rejects.toThrow('Yoco is not configured');
  });

  it('should create a checkout session and return URL', async () => {
    global.fetch = jest.fn().mockResolvedValue({
      ok: true,
      json: async () => ({ id: 'checkout_123', checkout_url: 'https://checkout.yoco.com/123' }),
    });

    const result = await createYocoCheckout(testConfig, 'personal', 'ref_1');
    expect(result.checkoutUrl).toBe('https://checkout.yoco.com/123');
    expect(result.checkoutId).toBe('checkout_123');
    expect(global.fetch).toHaveBeenCalledWith(
      'https://api.yoco.com/checkout/sessions',
      expect.objectContaining({ method: 'POST' })
    );
  });

  it('should use url field fallback', async () => {
    global.fetch = jest.fn().mockResolvedValue({
      ok: true,
      json: async () => ({ checkout_id: 'ci_1', url: 'https://checkout.yoco.com/fallback' }),
    });
    const result = await createYocoCheckout(testConfig, 'personal', 'ref_2');
    expect(result.checkoutUrl).toBe('https://checkout.yoco.com/fallback');
    expect(result.checkoutId).toBe('ci_1');
  });

  it('should throw when Yoco API returns error', async () => {
    global.fetch = jest.fn().mockResolvedValue({
      ok: false,
      status: 400,
      text: async () => 'Bad request',
    });
    await expect(createYocoCheckout(testConfig, 'personal', 'ref_1'))
      .rejects.toThrow('Yoco checkout creation failed');
  });
});

describe('yocoRouter', () => {
  let db: DatabaseManager;
  let app: express.Express;

  beforeEach(() => {
    db = new DatabaseManager(':memory:');
    app = express();
    app.use(express.raw({ type: '*/*' }));
    app.use('/api/webhooks/yoco', yocoRouter(db, testConfig));
  });

  afterEach(() => db.close());

  function sign(payload: string): string {
    return crypto.createHmac('sha256', testConfig.yoco.webhookSecret)
      .update(Buffer.from(payload)).digest('hex');
  }

  it('should return 401 for missing signature', async () => {
    const res = await request(app)
      .post('/api/webhooks/yoco')
      .set('Content-Type', 'application/json')
      .send('{}');
    expect(res.status).toBe(401);
  });

  it('should return 401 for invalid signature', async () => {
    const res = await request(app)
      .post('/api/webhooks/yoco')
      .set('Content-Type', 'application/json')
      .set('x-yoco-signature', 'invalid')
      .send('{}');
    expect(res.status).toBe(401);
  });

  it('should return 400 for invalid JSON', async () => {
    const payload = 'not-json';
    const res = await request(app)
      .post('/api/webhooks/yoco')
      .set('Content-Type', 'application/json')
      .set('x-yoco-signature', sign(payload))
      .send(payload);
    expect(res.status).toBe(400);
  });

  it('should activate subscription on payment success', async () => {
    const event = {
      id: 'evt_yoco_1',
      type: 'payment.success',
      data: {
        customer: { email: 'yoco@test.com' },
        reference: 'ref_yoco_1',
        metadata: { tier: 'personal' },
      },
    };
    const payload = JSON.stringify(event);
    const res = await request(app)
      .post('/api/webhooks/yoco')
      .set('Content-Type', 'application/json')
      .set('x-yoco-signature', sign(payload))
      .send(payload);
    expect(res.status).toBe(200);

    const customer = db.getCustomerByEmail('yoco@test.com');
    expect(customer).not.toBeNull();
    const sub = db.getActiveSubscriptionByCustomer(customer!.id);
    expect(sub?.status).toBe('active');
    expect(sub?.tier).toBe('personal');
    expect(sub?.provider).toBe('yoco');
  });

  it('should mark subscription past_due on payment failure', async () => {
    const customer = db.findOrCreateCustomer('yoco@test.com');
    const sub = db.createSubscription(customer.id, 'student', 'yoco');
    db.updateSubscription(sub.id, { status: 'active' });

    const event = {
      id: 'evt_yoco_fail_1',
      type: 'payment.failed',
      data: { email: 'yoco@test.com' },
    };
    const payload = JSON.stringify(event);
    const res = await request(app)
      .post('/api/webhooks/yoco')
      .set('Content-Type', 'application/json')
      .set('x-yoco-signature', sign(payload))
      .send(payload);
    expect(res.status).toBe(200);

    const updated = db.getSubscriptionById(sub.id);
    expect(updated?.status).toBe('past_due');
  });

  it('should return duplicate for repeated event ID', async () => {
    const event = { id: 'evt_dup_1', type: 'unknown', data: {} };
    const payload = JSON.stringify(event);
    await request(app)
      .post('/api/webhooks/yoco')
      .set('Content-Type', 'application/json')
      .set('x-yoco-signature', sign(payload))
      .send(payload);

    const res = await request(app)
      .post('/api/webhooks/yoco')
      .set('Content-Type', 'application/json')
      .set('x-yoco-signature', sign(payload))
      .send(payload);
    expect(res.status).toBe(200);
    expect(res.body.duplicate).toBe(true);
  });

  it('should handle payment.success without customer email gracefully', async () => {
    const event = { id: 'evt_no_email', type: 'payment.success', data: { reference: 'r1' } };
    const payload = JSON.stringify(event);
    const res = await request(app)
      .post('/api/webhooks/yoco')
      .set('Content-Type', 'application/json')
      .set('x-yoco-signature', sign(payload))
      .send(payload);
    expect(res.status).toBe(200);
  });
});
