/**
 * Billing Routes Tests
 */

import { DatabaseManager } from '../db/index';
import { AppConfig } from '../config';
import { billingRouter } from './billing';
import express from 'express';
import request from 'supertest';

const enabledConfig: AppConfig = {
  port: 3000,
  baseUrl: 'http://localhost:3000',
  paystackSecretKey: 'sk_test_123',
  yoco: {
    enabled: true,
    sandbox: true,
    secretKey: 'sk_live_test',
    webhookSecret: 'whsec_test',
    apiBase: 'https://api.yoco.com',
    checkoutBase: 'https://checkout.yoco.com',
  },
  paypal: {
    enabled: true,
    sandbox: true,
    clientId: 'test_client',
    clientSecret: 'test_secret',
    webhookId: 'wh_test',
    apiBase: 'https://api-m.sandbox.paypal.com',
  },
  databasePath: ':memory:',
};

const okResponse = (data: any) => ({ ok: true, status: 200, json: async () => data });
const errResponse = (status: number, text: string) => ({
  ok: false,
  status,
  text: async () => text,
});

function yocoFetch() {
  return jest.fn().mockResolvedValue(okResponse({
    id: 'checkout_1',
    checkout_url: 'https://checkout.yoco.com/1',
  }));
}

function paypalFetch() {
  return jest.fn()
    .mockResolvedValueOnce(okResponse({ access_token: 'tok', expires_in: 3600 }))
    .mockResolvedValueOnce(okResponse({ products: [{ id: 'prod_1' }] }))
    .mockResolvedValueOnce(okResponse({ plans: [{ id: 'plan_1' }] }))
    .mockResolvedValueOnce(okResponse({
      id: 'sub_1',
      links: [{ rel: 'approve', href: 'https://paypal.com/approve' }],
    }));
}

describe('billingRouter', () => {
  let db: DatabaseManager;
  let app: express.Express;
  const originalFetch = global.fetch;

  beforeEach(() => {
    db = new DatabaseManager(':memory:');
    app = express();
    app.use(express.json());
    app.use('/api/billing', billingRouter(db, enabledConfig));
  });

  afterEach(() => {
    global.fetch = originalFetch;
    db.close();
  });

  describe('POST /api/billing/checkout', () => {
    it('should return 400 for missing tier or provider', async () => {
      const res = await request(app).post('/api/billing/checkout').send({});
      expect(res.status).toBe(400);
      expect(res.body.error).toBe('Missing tier or provider');
    });

    it('should return 400 for invalid tier', async () => {
      const res = await request(app)
        .post('/api/billing/checkout')
        .send({ tier: 'invalid', provider: 'yoco' });
      expect(res.status).toBe(400);
      expect(res.body.error).toBe('Invalid tier');
    });

    it('should return 400 for invalid provider', async () => {
      const res = await request(app)
        .post('/api/billing/checkout')
        .send({ tier: 'personal', provider: 'stripe' });
      expect(res.status).toBe(400);
      expect(res.body.error).toBe('Invalid provider');
    });

    it('should return 503 when Yoco is disabled', async () => {
      const disabled = { ...enabledConfig, yoco: { ...enabledConfig.yoco, enabled: false } };
      const localApp = express();
      localApp.use(express.json());
      localApp.use('/api/billing', billingRouter(db, disabled));
      const res = await request(localApp)
        .post('/api/billing/checkout')
        .send({ tier: 'personal', provider: 'yoco' });
      expect(res.status).toBe(503);
      expect(res.body.error).toBe('Yoco is not configured');
    });

    it('should return 503 when PayPal is disabled', async () => {
      const disabled = { ...enabledConfig, paypal: { ...enabledConfig.paypal, enabled: false } };
      const localApp = express();
      localApp.use(express.json());
      localApp.use('/api/billing', billingRouter(db, disabled));
      const res = await request(localApp)
        .post('/api/billing/checkout')
        .send({ tier: 'personal', provider: 'paypal', customerEmail: 'a@b.com' });
      expect(res.status).toBe(503);
      expect(res.body.error).toBe('PayPal is not configured');
    });

    it('should create a Yoco checkout', async () => {
      global.fetch = yocoFetch();
      const res = await request(app)
        .post('/api/billing/checkout')
        .send({ tier: 'personal', provider: 'yoco' });
      expect(res.status).toBe(200);
      expect(res.body.checkoutUrl).toBe('https://checkout.yoco.com/1');
      expect(res.body.provider).toBe('yoco');
      expect(res.body.tier).toBe('personal');
      expect(res.body.reference).toContain('r3mac-yoco-personal');
    });

    it('should create a PayPal subscription', async () => {
      global.fetch = paypalFetch();
      const res = await request(app)
        .post('/api/billing/checkout')
        .send({ tier: 'personal', provider: 'paypal', customerEmail: 'a@b.com' });
      expect(res.status).toBe(200);
      expect(res.body.approvalUrl).toBe('https://paypal.com/approve');
      expect(res.body.subscriptionId).toBe('sub_1');
      expect(res.body.provider).toBe('paypal');
    });

    it('should require customerEmail for PayPal', async () => {
      const res = await request(app)
        .post('/api/billing/checkout')
        .send({ tier: 'personal', provider: 'paypal' });
      expect(res.status).toBe(400);
      expect(res.body.error).toBe('customerEmail is required for PayPal');
    });

    it('should reject non-billable tiers (Free Student / Custom Fleet Agency)', async () => {
      for (const tier of ['student', 'agency']) {
        const res = await request(app)
          .post('/api/billing/checkout')
          .send({ tier, provider: 'yoco' });
        expect(res.status).toBe(400);
        expect(res.body.error).toBe('Tier is not available via hosted checkout');
        expect(res.body.tier).toBe(tier);
        expect(res.body.price_label).toBeTruthy();
      }
    });

    it('should return 500 when checkout creation fails', async () => {
      global.fetch = jest.fn().mockResolvedValue(errResponse(400, 'bad request'));
      const res = await request(app)
        .post('/api/billing/checkout')
        .send({ tier: 'personal', provider: 'yoco' });
      expect(res.status).toBe(500);
      expect(res.body.error).toBe('Checkout creation failed');
    });
  });

  describe('POST /api/billing/paypal/subscription', () => {
    it('should return 400 for missing fields', async () => {
      const res = await request(app).post('/api/billing/paypal/subscription').send({});
      expect(res.status).toBe(400);
      expect(res.body.error).toBe('Missing tier or customerEmail');
    });

    it('should return 503 when PayPal disabled', async () => {
      const disabled = { ...enabledConfig, paypal: { ...enabledConfig.paypal, enabled: false } };
      const localApp = express();
      localApp.use(express.json());
      localApp.use('/api/billing', billingRouter(db, disabled));
      const res = await request(localApp)
        .post('/api/billing/paypal/subscription')
        .send({ tier: 'personal', customerEmail: 'a@b.com' });
      expect(res.status).toBe(503);
    });

    it('should return 400 for invalid tier', async () => {
      const res = await request(app)
        .post('/api/billing/paypal/subscription')
        .send({ tier: 'invalid', customerEmail: 'a@b.com' });
      expect(res.status).toBe(400);
      expect(res.body.error).toBe('Invalid tier');
    });

    it('should create a PayPal subscription', async () => {
      global.fetch = paypalFetch();
      const res = await request(app)
        .post('/api/billing/paypal/subscription')
        .send({ tier: 'business', customerEmail: 'a@b.com' });
      expect(res.status).toBe(200);
      expect(res.body.approvalUrl).toBe('https://paypal.com/approve');
      expect(res.body.subscriptionId).toBe('sub_1');
      expect(res.body.customerEmail).toBe('a@b.com');
    });

    it('should reject non-billable tiers on paypal/subscription', async () => {
      const res = await request(app)
        .post('/api/billing/paypal/subscription')
        .send({ tier: 'student', customerEmail: 'a@b.com' });
      expect(res.status).toBe(400);
      expect(res.body.error).toBe('Tier is not available via hosted checkout');
    });

    it('should return 500 on error', async () => {
      global.fetch = jest.fn().mockResolvedValue(errResponse(401, 'unauthorized'));
      const res = await request(app)
        .post('/api/billing/paypal/subscription')
        .send({ tier: 'personal', customerEmail: 'a@b.com' });
      expect(res.status).toBe(500);
      expect(res.body.error).toBe('Subscription creation failed');
    });
  });

  describe('GET /api/billing/entitlements/:customerId', () => {
    it('should return entitlements for a customer with an active subscription', async () => {
      const customer = db.createCustomer('entitlement@test.com');
      const sub = db.createSubscription(customer.id, 'personal', 'paypal');
      db.updateSubscription(sub.id, { status: 'active' });

      const res = await request(app).get(`/api/billing/entitlements/${customer.id}`);
      expect(res.status).toBe(200);
      expect(res.body.customerId).toBe(customer.id);
      expect(res.body.tier).toBe('personal');
      expect(res.body.status).toBe('active');
      expect(res.body.appAccess).toContain('study');
      expect(res.body.appAccess).toContain('gimp');
    });

    it('should return null entitlements for an unknown customer', async () => {
      const res = await request(app).get('/api/billing/entitlements/unknown');
      expect(res.status).toBe(200);
      expect(res.body.tier).toBeNull();
    });
  });

  describe('GET /api/billing/providers', () => {
    it('should list enabled providers', async () => {
      const res = await request(app).get('/api/billing/providers');
      expect(res.status).toBe(200);
      expect(res.body.providers.yoco.enabled).toBe(true);
      expect(res.body.providers.paypal.enabled).toBe(true);
      expect(res.body.tiers).toEqual(['student', 'personal', 'business', 'agency']);
    });

    it('should list providers as disabled', async () => {
      const disabled = {
        ...enabledConfig,
        yoco: { ...enabledConfig.yoco, enabled: false },
        paypal: { ...enabledConfig.paypal, enabled: false },
      };
      const localApp = express();
      localApp.use('/api/billing', billingRouter(db, disabled));
      const res = await request(localApp).get('/api/billing/providers');
      expect(res.status).toBe(200);
      expect(res.body.providers.yoco.enabled).toBe(false);
      expect(res.body.providers.paypal.enabled).toBe(false);
    });
  });
});
