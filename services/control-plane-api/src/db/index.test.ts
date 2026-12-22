/**
 * Database Manager Tests
 */

import { DatabaseManager } from './index';
import path from 'node:path';

describe('DatabaseManager', () => {
  let db: DatabaseManager;

  beforeEach(() => {
    db = new DatabaseManager(':memory:');
  });

  afterEach(() => {
    db.close();
  });

  describe('Customer operations', () => {
    it('should create a customer', () => {
      const customer = db.createCustomer('test@example.com');
      expect(customer.email).toBe('test@example.com');
      expect(customer.id).toBeDefined();
      expect(customer.created_at).toBeDefined();
    });

    it('should get customer by id', () => {
      const created = db.createCustomer('test@example.com');
      const found = db.getCustomerById(created.id);
      expect(found).not.toBeNull();
      expect(found?.email).toBe('test@example.com');
    });

    it('should return null for non-existent customer', () => {
      const found = db.getCustomerById('non-existent');
      expect(found).toBeNull();
    });

    it('should get customer by email', () => {
      db.createCustomer('test@example.com');
      const found = db.getCustomerByEmail('test@example.com');
      expect(found).not.toBeNull();
      expect(found?.email).toBe('test@example.com');
    });

    it('should find or create customer', () => {
      const first = db.findOrCreateCustomer('test@example.com');
      const second = db.findOrCreateCustomer('test@example.com');
      expect(first.id).toBe(second.id);
    });

    it('should update provider_customer_id on findOrCreate', () => {
      const first = db.findOrCreateCustomer('test@example.com');
      expect(first.provider_customer_id).toBeNull();

      const second = db.findOrCreateCustomer('test@example.com', 'cust_123');
      expect(second.provider_customer_id).toBe('cust_123');
    });
  });

  describe('Subscription operations', () => {
    it('should create a subscription', () => {
      const customer = db.createCustomer('test@example.com');
      const sub = db.createSubscription(customer.id, 'personal', 'yoco');
      expect(sub.customer_id).toBe(customer.id);
      expect(sub.tier).toBe('personal');
      expect(sub.provider).toBe('yoco');
      expect(sub.status).toBe('pending');
    });

    it('should get subscription by id', () => {
      const customer = db.createCustomer('test@example.com');
      const created = db.createSubscription(customer.id, 'business', 'paypal');
      const found = db.getSubscriptionById(created.id);
      expect(found).not.toBeNull();
      expect(found?.tier).toBe('business');
    });

    it('should get subscription by provider id', () => {
      const customer = db.createCustomer('test@example.com');
      const created = db.createSubscription(customer.id, 'student', 'yoco');
      db.updateSubscription(created.id, {
        provider_subscription_id: 'yoco_sub_123',
      });

      const found = db.getSubscriptionByProviderId('yoco', 'yoco_sub_123');
      expect(found).not.toBeNull();
      expect(found?.id).toBe(created.id);
    });

    it('should get active subscription by customer', () => {
      const customer = db.createCustomer('test@example.com');
      const sub = db.createSubscription(customer.id, 'personal', 'yoco');
      db.updateSubscription(sub.id, { status: 'active' });

      const found = db.getActiveSubscriptionByCustomer(customer.id);
      expect(found).not.toBeNull();
      expect(found?.status).toBe('active');
    });

    it('should not return expired subscriptions as active', () => {
      const customer = db.createCustomer('test@example.com');
      const sub = db.createSubscription(customer.id, 'student', 'yoco');
      db.updateSubscription(sub.id, { status: 'expired' });

      const found = db.getActiveSubscriptionByCustomer(customer.id);
      expect(found).toBeNull();
    });

    it('should update subscription', () => {
      const customer = db.createCustomer('test@example.com');
      const sub = db.createSubscription(customer.id, 'student', 'yoco');
      const updated = db.updateSubscription(sub.id, { status: 'active' });
      expect(updated?.status).toBe('active');
    });
  });

  describe('Webhook event operations', () => {
    it('should record a webhook event', () => {
      const result = db.recordWebhookEvent('yoco', 'evt_123', '{"test": true}');
      expect(result).toBe(true);
    });

    it('should reject duplicate webhook events', () => {
      db.recordWebhookEvent('yoco', 'evt_123', '{"test": true}');
      const result = db.recordWebhookEvent('yoco', 'evt_123', '{"test": true}');
      expect(result).toBe(false);
    });

    it('should check if webhook event is processed', () => {
      expect(db.isWebhookEventProcessed('yoco', 'evt_123')).toBe(false);
      db.recordWebhookEvent('yoco', 'evt_123', '{"test": true}');
      expect(db.isWebhookEventProcessed('yoco', 'evt_123')).toBe(true);
    });

    it('should treat different providers as separate events', () => {
      db.recordWebhookEvent('yoco', 'evt_123', '{}');
      expect(db.isWebhookEventProcessed('paypal', 'evt_123')).toBe(false);
    });
  });

  describe('constructor and utilities', () => {
    it('should accept a custom schema path', () => {
      const customSchema = path.join(__dirname, 'schema.sql');
      const customDb = new DatabaseManager(':memory:', customSchema);
      const customer = customDb.createCustomer('custom@test.com');
      expect(customer.email).toBe('custom@test.com');
      customDb.close();
    });

    it('should expose the underlying database via getDb', () => {
      expect(db.getDb()).toBeDefined();
    });

    it('should handle updateSubscription with no updates', () => {
      const customer = db.createCustomer('test@example.com');
      const sub = db.createSubscription(customer.id, 'student', 'yoco');
      const result = db.updateSubscription(sub.id, {});
      expect(result?.id).toBe(sub.id);
    });

    it('should return null for non-existent subscription update', () => {
      const result = db.updateSubscription('non-existent', { status: 'active' });
      expect(result).toBeNull();
    });

    it('should return null for non-existent subscription by id', () => {
      expect(db.getSubscriptionById('non-existent')).toBeNull();
    });

    it('should return null for non-existent subscription by provider id', () => {
      expect(db.getSubscriptionByProviderId('yoco', 'non-existent')).toBeNull();
    });

    it('should load manifest-driven tier entitlements', () => {
      const manifestPath = require('node:path').join(__dirname, '../../../../scripts/r3mac_manifest.json');
      db.loadManifestEntitlements(manifestPath);
      const customer = db.createCustomer('manifest@test.com');
      const sub = db.createSubscription(customer.id, 'business', 'paypal');
      db.updateSubscription(sub.id, { status: 'active' });
      const ent = db.syncEntitlements(customer.id);
      expect(ent.appAccess).toContain('invoices');
      expect(ent.appAccess).toContain('clients');
      expect(ent.appAccess).toContain('admin');
      expect(ent.appAccess).toHaveLength(12);
    });

    it('should ignore invalid manifest paths gracefully', () => {
      db.loadManifestEntitlements('/nonexistent/manifest.json');
      const customer = db.createCustomer('fallback@test.com');
      const sub = db.createSubscription(customer.id, 'business', 'yoco');
      db.updateSubscription(sub.id, { status: 'active' });
      const ent = db.syncEntitlements(customer.id);
      expect(ent.appAccess).toContain('invoices'); // falls back to built-in map
    });
  });

  describe('syncEntitlements', () => {
    it('should return null entitlements for non-existent customer', () => {
      const result = db.syncEntitlements('non-existent');
      expect(result.tier).toBeNull();
      expect(result.status).toBeNull();
      expect(result.appAccess).toBeNull();
    });

    it('should return entitlements for active subscription', () => {
      const customer = db.createCustomer('test@example.com');
      const sub = db.createSubscription(customer.id, 'personal', 'yoco');
      db.updateSubscription(sub.id, { status: 'active' });

      const result = db.syncEntitlements(customer.id);
      expect(result.tier).toBe('personal');
      expect(result.status).toBe('active');
      expect(result.provider).toBe('yoco');
      expect(result.appAccess).toContain('study');
      expect(result.appAccess).toContain('write');
      expect(result.appAccess).toContain('gimp');
    });

    it('should return correct app access for student tier', () => {
      const customer = db.createCustomer('test@example.com');
      const sub = db.createSubscription(customer.id, 'student', 'paypal');
      db.updateSubscription(sub.id, { status: 'active' });

      const result = db.syncEntitlements(customer.id);
      expect(result.appAccess).toEqual(['study', 'write', 'research', 'revise', 'create']);
    });

    it('should return correct app access for business tier', () => {
      const customer = db.createCustomer('test@example.com');
      const sub = db.createSubscription(customer.id, 'business', 'paypal');
      db.updateSubscription(sub.id, { status: 'active' });

      const result = db.syncEntitlements(customer.id);
      expect(result.appAccess).toContain('zoho');
      expect(result.appAccess).toContain('admin');
    });
  });
});
