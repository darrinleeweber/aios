import Database from 'better-sqlite3';
import path from 'node:path';
import fs from 'node:fs';
import crypto from 'node:crypto';

export interface Customer {
  id: string;
  email: string;
  provider_customer_id: string | null;
  created_at: string;
  updated_at: string;
}

export interface Subscription {
  id: string;
  customer_id: string;
  tier: 'student' | 'personal' | 'business' | 'agency';
  status: 'pending' | 'active' | 'trialing' | 'past_due' | 'paused' | 'cancelled' | 'expired';
  provider: 'yoco' | 'paypal' | 'paystack';
  provider_subscription_id: string | null;
  current_period_end: string | null;
  cancel_at_period_end: number;
  created_at: string;
  updated_at: string;
}

export interface WebhookEvent {
  id: string;
  provider: 'yoco' | 'paypal' | 'paystack';
  provider_event_id: string;
  payload_hash: string;
  processed_at: string;
  status: string;
  error: string | null;
}

export interface Entitlement {
  customerId: string;
  tier: string | null;
  status: string | null;
  appAccess: string[] | null;
  provider: string | null;
}

type SubscriptionRow = Subscription & {
  [key: string]: unknown;
};

type CustomerRow = Customer & {
  [key: string]: unknown;
};

type WebhookEventRow = WebhookEvent & {
  [key: string]: unknown;
};

export class DatabaseManager {
  private db: Database.Database;
  private schemaPath: string;
  private manifestEntitlements: Record<string, string[]> = {};

  constructor(dbPath: string = ':memory:', schemaPath?: string) {
    this.db = new Database(dbPath);
    this.db.pragma('journal_mode = WAL');
    this.db.pragma('foreign_keys = ON');

    if (schemaPath) {
      this.schemaPath = schemaPath;
    } else {
      this.schemaPath = path.join(__dirname, 'schema.sql');
    }

    this.initialize();
  }

  private initialize(): void {
    const schema = fs.readFileSync(this.schemaPath, 'utf-8');
    this.db.exec(schema);
  }

  // ── Customer operations ──//

  createCustomer(email: string, providerCustomerId?: string): Customer {
    const id = crypto.randomBytes(16).toString('hex');
    const now = new Date().toISOString();
    const stmt = this.db.prepare(
      `INSERT INTO customers (id, email, provider_customer_id, created_at, updated_at)
       VALUES (?, ?, ?, ?, ?)`
    );
    stmt.run(id, email, providerCustomerId ?? null, now, now);
    const created = this.getCustomerById(id);
    if (!created) throw new Error('Failed to create customer');
    return created;
  }

  getCustomerById(id: string): Customer | null {
    const row = this.db.prepare('SELECT * FROM customers WHERE id = ?').get(id) as CustomerRow | undefined;
    if (!row) return null;
    return this.mapCustomerRow(row);
  }

  getCustomerByEmail(email: string): Customer | null {
    const row = this.db.prepare('SELECT * FROM customers WHERE email = ?').get(email) as CustomerRow | undefined;
    if (!row) return null;
    return this.mapCustomerRow(row);
  }

  findOrCreateCustomer(email: string, providerCustomerId?: string): Customer {
    const existing = this.getCustomerByEmail(email);
    if (existing) {
      if (providerCustomerId && !existing.provider_customer_id) {
        this.db.prepare(
          `UPDATE customers SET provider_customer_id = ?, updated_at = datetime('now') WHERE id = ?`
        ).run(providerCustomerId, existing.id);
        const updated = this.getCustomerById(existing.id);
        if (!updated) throw new Error('Failed to update customer');
        return updated;
      }
      return existing;
    }
    return this.createCustomer(email, providerCustomerId);
  }

  // ── Subscription operations ──//

  createSubscription(customerId: string, tier: string, provider: string): Subscription {
    const id = crypto.randomBytes(16).toString('hex');
    const now = new Date().toISOString();
    const stmt = this.db.prepare(
      `INSERT INTO subscriptions (id, customer_id, tier, status, provider, created_at, updated_at)
       VALUES (?, ?, ?, 'pending', ?, ?, ?)`
    );
    stmt.run(id, customerId, tier, provider, now, now);
    const sub = this.getSubscriptionById(id);
    if (!sub) throw new Error('Failed to create subscription');
    return sub;
  }

  getSubscriptionById(id: string): Subscription | null {
    const row = this.db.prepare('SELECT * FROM subscriptions WHERE id = ?').get(id) as SubscriptionRow | undefined;
    if (!row) return null;
    return this.mapSubscriptionRow(row);
  }

  getSubscriptionByProviderId(provider: string, providerSubscriptionId: string): Subscription | null {
    const row = this.db.prepare(
      `SELECT * FROM subscriptions WHERE provider = ? AND provider_subscription_id = ?`
    ).get(provider, providerSubscriptionId) as SubscriptionRow | undefined;
    if (!row) return null;
    return this.mapSubscriptionRow(row);
  }

  getActiveSubscriptionByCustomer(customerId: string): Subscription | null {
    const row = this.db.prepare(
      `SELECT * FROM subscriptions
       WHERE customer_id = ? AND status IN ('active', 'trialing', 'past_due')
       ORDER BY created_at DESC LIMIT 1`
    ).get(customerId) as SubscriptionRow | undefined;
    if (!row) return null;
    return this.mapSubscriptionRow(row);
  }

  updateSubscription(id: string, updates: Partial<Subscription>): Subscription | null {
    const fields: string[] = [];
    const values: unknown[] = [];

    if (updates.status !== undefined) { fields.push('status = ?'); values.push(updates.status); }
    if (updates.tier !== undefined) { fields.push('tier = ?'); values.push(updates.tier); }
    if (updates.provider_subscription_id !== undefined) { fields.push('provider_subscription_id = ?'); values.push(updates.provider_subscription_id); }
    if (updates.current_period_end !== undefined) { fields.push('current_period_end = ?'); values.push(updates.current_period_end); }
    if (updates.cancel_at_period_end !== undefined) { fields.push('cancel_at_period_end = ?'); values.push(updates.cancel_at_period_end); }
    if (updates.provider !== undefined) { fields.push('provider = ?'); values.push(updates.provider); }

    if (fields.length === 0) {
      return this.getSubscriptionById(id);
    }

    fields.push('updated_at = datetime(\'now\')');
    values.push(id);

    const stmt = this.db.prepare(
      `UPDATE subscriptions SET ${fields.join(', ')} WHERE id = ?`
    );
    stmt.run(...values);
    return this.getSubscriptionById(id);
  }

  // ── Webhook event operations ──//

  recordWebhookEvent(provider: string, providerEventId: string, payload: string): boolean {
    const payloadHash = crypto.createHash('sha256').update(payload).digest('hex');

    try {
      const stmt = this.db.prepare(
        `INSERT INTO webhook_events (provider, provider_event_id, payload_hash, processed_at, status)
         VALUES (?, ?, ?, datetime('now'), 'processed')`
      );
      stmt.run(provider, providerEventId, payloadHash);
      return true; // New event
    } catch (err) {
      // UNIQUE constraint violation on (provider, provider_event_id) — duplicate
      return false;
    }
  }

  isWebhookEventProcessed(provider: string, providerEventId: string): boolean {
    const row = this.db.prepare(
      `SELECT 1 FROM webhook_events WHERE provider = ? AND provider_event_id = ?`
    ).get(provider, providerEventId);
    return !!row;
  }

  // ── Entitlement sync ──//

  syncEntitlements(customerId: string): Entitlement {
    const customer = this.getCustomerById(customerId);
    if (!customer) {
      return {
        customerId,
        tier: null,
        status: null,
        appAccess: null,
        provider: null,
      };
    }

    const subscription = this.getActiveSubscriptionByCustomer(customerId);

    if (!subscription) {
      return {
        customerId,
        tier: null,
        status: null,
        appAccess: null,
        provider: null,
      };
    }

    const appAccess = this.tierToAppAccess(subscription.tier);

    return {
      customerId: customer.id,
      tier: subscription.tier,
      status: subscription.status,
      appAccess,
      provider: subscription.provider,
    };
  }

  /**
   * Load canonical tier -> tiles_unlocked entitlements from r3mac_manifest.json.
   * Called at server startup so syncEntitlements() is manifest-driven rather
   * than relying on hardcoded fallback lists.
   */
  loadManifestEntitlements(manifestPath: string): void {
    try {
      const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf-8'));
      const map: Record<string, string[]> = {};
      for (const [name, spec] of Object.entries(manifest.tiers || {}) as Array<[string, any]>) {
        if (Array.isArray(spec.tiles_unlocked)) {
          map[name] = spec.tiles_unlocked;
        }
      }
      this.manifestEntitlements = map;
    } catch (err) {
      console.warn(`Could not load manifest entitlements from ${manifestPath}:`, err);
    }
  }

  private tierToAppAccess(tier: string): string[] {
    if (this.manifestEntitlements[tier]) {
      return this.manifestEntitlements[tier];
    }
    const tierAppMap: Record<string, string[]> = {
      student: ['study', 'write', 'research', 'revise', 'create'],
      personal: ['study', 'write', 'research', 'revise', 'create', 'gimp', 'krita', 'workflows'],
      business: ['study', 'write', 'research', 'revise', 'create', 'gimp', 'krita', 'workflows', 'zoho', 'invoices', 'clients', 'admin'],
      agency: ['study', 'write', 'research', 'revise', 'create', 'gimp', 'krita', 'workflows', 'zoho', 'invoices', 'clients', 'admin'],
    };
    return tierAppMap[tier] || [];
  }

  // ── Utilities ──//

  close(): void {
    this.db.close();
  }

  getDb(): Database.Database {
    return this.db;
  }

  private mapCustomerRow(row: CustomerRow): Customer {
    return {
      id: row.id as string,
      email: row.email as string,
      provider_customer_id: row.provider_customer_id as string | null,
      created_at: row.created_at as string,
      updated_at: row.updated_at as string,
    };
  }

  private mapSubscriptionRow(row: SubscriptionRow): Subscription {
    return {
      id: row.id as string,
      customer_id: row.customer_id as string,
      tier: row.tier as 'student' | 'personal' | 'business' | 'agency',
      status: row.status as 'pending' | 'active' | 'trialing' | 'past_due' | 'paused' | 'cancelled' | 'expired',
      provider: row.provider as 'yoco' | 'paypal' | 'paystack',
      provider_subscription_id: row.provider_subscription_id as string | null,
      current_period_end: row.current_period_end as string | null,
      cancel_at_period_end: row.cancel_at_period_end as number,
      created_at: row.created_at as string,
      updated_at: row.updated_at as string,
    };
  }
}
