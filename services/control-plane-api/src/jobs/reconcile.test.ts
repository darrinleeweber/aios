/**
 * Reconciliation Job Tests
 */

import {
  mapProviderStatus,
  reconcileSubscriptions,
  queryProviderStatus,
  startReconciliationScheduler,
} from './reconcile';
import { DatabaseManager, Subscription } from '../db/index';
import { AppConfig } from '../config';

const baseConfig: AppConfig = {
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
    enabled: false,
    sandbox: true,
    clientId: '',
    clientSecret: '',
    webhookId: '',
    apiBase: 'https://api-m.sandbox.paypal.com',
  },
  databasePath: ':memory:',
};

function paypalConfig(): AppConfig {
  return {
    ...baseConfig,
    paypal: { ...baseConfig.paypal, enabled: true, clientId: 'id', clientSecret: 'secret' },
  };
}

function makeSub(overrides: Partial<Subscription> = {}): Subscription {
  return {
    id: 'sub_1',
    customer_id: 'cust_1',
    tier: 'student',
    status: 'active',
    provider: 'paypal',
    provider_subscription_id: 'pp_sub_1',
    current_period_end: null,
    cancel_at_period_end: 0,
    created_at: '',
    updated_at: '',
    ...overrides,
  };
}

describe('mapProviderStatus', () => {
  it('should map active statuses', () => {
    expect(mapProviderStatus('paypal', 'ACTIVE')).toBe('active');
    expect(mapProviderStatus('paypal', 'COMPLETED')).toBe('active');
    expect(mapProviderStatus('paypal', 'SUCCEEDED')).toBe('active');
    expect(mapProviderStatus('paystack', 'PAID')).toBe('active');
  });

  it('should map trialing statuses', () => {
    expect(mapProviderStatus('paypal', 'TRIALING')).toBe('trialing');
    expect(mapProviderStatus('paypal', 'TRIAL')).toBe('trialing');
  });

  it('should map past-due statuses', () => {
    expect(mapProviderStatus('paypal', 'PAST_DUE')).toBe('past_due');
    expect(mapProviderStatus('paypal', 'PASTDUE')).toBe('past_due');
    expect(mapProviderStatus('paypal', 'FAILED')).toBe('past_due');
    expect(mapProviderStatus('paypal', 'DENIED')).toBe('past_due');
  });

  it('should map paused statuses', () => {
    expect(mapProviderStatus('paypal', 'PAUSED')).toBe('paused');
    expect(mapProviderStatus('paypal', 'SUSPENDED')).toBe('paused');
  });

  it('should map cancelled and expired statuses', () => {
    expect(mapProviderStatus('paypal', 'CANCELLED')).toBe('cancelled');
    expect(mapProviderStatus('paypal', 'CANCELED')).toBe('cancelled');
    expect(mapProviderStatus('paypal', 'CANCEL')).toBe('cancelled');
    expect(mapProviderStatus('paypal', 'EXPIRED')).toBe('expired');
  });

  it('should default unknown statuses to pending', () => {
    expect(mapProviderStatus('paypal', 'SOMETHING_NEW')).toBe('pending');
  });
});

describe('queryProviderStatus', () => {
  const originalFetch = global.fetch;
  afterEach(() => { global.fetch = originalFetch; });

  it('should return null when no provider subscription id', async () => {
    const result = await queryProviderStatus(baseConfig, makeSub({ provider_subscription_id: null }));
    expect(result).toBeNull();
  });

  it('should return null for disabled PayPal', async () => {
    const result = await queryProviderStatus(baseConfig, makeSub());
    expect(result).toBeNull();
  });

  it('should return null for Yoco (no status API in v1)', async () => {
    const result = await queryProviderStatus(baseConfig, makeSub({ provider: 'yoco' }));
    expect(result).toBeNull();
  });

  it('should return null for Paystack (no polling API in v1)', async () => {
    const result = await queryProviderStatus(baseConfig, makeSub({ provider: 'paystack' }));
    expect(result).toBeNull();
  });

  it('should query PayPal and return the status', async () => {
    global.fetch = jest.fn()
      .mockResolvedValueOnce({ ok: true, json: async () => ({ access_token: 'tok', expires_in: 3600 }) })
      .mockResolvedValueOnce({ ok: true, json: async () => ({ id: 'pp_sub_1', status: 'ACTIVE' }) });
    const result = await queryProviderStatus(paypalConfig(), makeSub());
    expect(result).toBe('ACTIVE');
    expect(global.fetch).toHaveBeenCalledWith(
      'https://api-m.sandbox.paypal.com/v1/billing/subscriptions/pp_sub_1',
      expect.any(Object)
    );
  });

  it('should return null when provider query errors', async () => {
    global.fetch = jest.fn().mockResolvedValue({ ok: false, status: 500, text: async () => 'error' });
    const result = await queryProviderStatus(paypalConfig(), makeSub());
    expect(result).toBeNull();
  });
});

describe('reconcileSubscriptions', () => {
  let db: DatabaseManager;
  beforeEach(() => { db = new DatabaseManager(':memory:'); });
  afterEach(() => db.close());

  it('should skip subscriptions without provider status', async () => {
    const customer = db.createCustomer('a@b.com');
    db.createSubscription(customer.id, 'student', 'paypal');
    const summary = await reconcileSubscriptions(db, baseConfig);
    expect(summary.checked).toBe(1);
    expect(summary.changed).toBe(0);
    expect(summary.results).toHaveLength(0);
  });

  it('should skip terminal subscriptions', async () => {
    const customer = db.createCustomer('a@b.com');
    const sub = db.createSubscription(customer.id, 'student', 'paypal');
    db.updateSubscription(sub.id, { status: 'cancelled' });
    const summary = await reconcileSubscriptions(db, baseConfig);
    expect(summary.checked).toBe(0);
  });

  it('should reconcile multiple subscriptions', async () => {
    const customer = db.createCustomer('a@b.com');
    db.createSubscription(customer.id, 'student', 'paypal');
    db.createSubscription(customer.id, 'business', 'yoco');
    const summary = await reconcileSubscriptions(db, baseConfig);
    expect(summary.checked).toBe(2);
    expect(summary.timestamp).toBeDefined();
  });

  it('should update local status when provider status differs', async () => {
    const originalFetch = global.fetch;
    global.fetch = jest.fn()
      .mockResolvedValueOnce({ ok: true, json: async () => ({ access_token: 'tok', expires_in: 3600 }) })
      .mockResolvedValueOnce({ ok: true, json: async () => ({ id: 'pp_sub_1', status: 'CANCELLED' }) });

    const customer = db.createCustomer('a@b.com');
    const sub = db.createSubscription(customer.id, 'student', 'paypal');
    db.updateSubscription(sub.id, { status: 'active', provider_subscription_id: 'pp_sub_1' });

    const summary = await reconcileSubscriptions(db, paypalConfig());
    expect(summary.changed).toBe(1);
    expect(summary.results[0].changed).toBe(true);
    expect(db.getSubscriptionById(sub.id)?.status).toBe('cancelled');

    global.fetch = originalFetch;
  });

  it('should not update when provider status matches', async () => {
    const originalFetch = global.fetch;
    global.fetch = jest.fn()
      .mockResolvedValueOnce({ ok: true, json: async () => ({ access_token: 'tok', expires_in: 3600 }) })
      .mockResolvedValueOnce({ ok: true, json: async () => ({ id: 'pp_sub_1', status: 'ACTIVE' }) });

    const customer = db.createCustomer('a@b.com');
    const sub = db.createSubscription(customer.id, 'student', 'paypal');
    db.updateSubscription(sub.id, { status: 'active', provider_subscription_id: 'pp_sub_1' });

    const summary = await reconcileSubscriptions(db, paypalConfig());
    expect(summary.changed).toBe(0);
    expect(summary.results[0].changed).toBe(false);

    global.fetch = originalFetch;
  });
});

describe('startReconciliationScheduler', () => {
  it('should start and stop a scheduler', () => {
    const db = new DatabaseManager(':memory:');
    const handle = startReconciliationScheduler(db, baseConfig, 60000);
    expect(handle.stop).toBeInstanceOf(Function);
    handle.stop();
    db.close();
  });

  it('should run reconciliation on interval and handle results', async () => {
    jest.useFakeTimers();
    const db = new DatabaseManager(':memory:');
    const handle = startReconciliationScheduler(db, baseConfig, 1000);
    // Advance the fake clock so the scheduled run executes
    jest.advanceTimersByTime(1000);
    // Allow any promises scheduled by the timer to settle
    await Promise.resolve();
    handle.stop();
    db.close();
    jest.useRealTimers();
  });

  it('should alert after repeated failures', async () => {
    jest.useFakeTimers();
    const consoleSpy = jest.spyOn(console, 'error').mockImplementation(() => {});
    const db = new DatabaseManager(':memory:');
    const handle = startReconciliationScheduler(db, baseConfig, 1000);

    // Force reconcileSubscriptions to throw by closing the DB underneath it
    db.close();
    for (let i = 0; i < 3; i++) {
      jest.advanceTimersByTime(1000);
      await Promise.resolve();
    }
    expect(consoleSpy).toHaveBeenCalled();
    handle.stop();
    jest.useRealTimers();
    consoleSpy.mockRestore();
  });
});
