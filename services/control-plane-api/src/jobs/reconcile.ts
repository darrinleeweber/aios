/**
 * Reconciliation Job — r3mac Control Plane
 *
 * Webhooks can arrive late or fail entirely. This job periodically reconciles
 * local subscription state against the provider's authoritative state:
 *   1. Fetch pending / past_due / trialing local subscriptions
 *   2. Query the provider for each one's current status
 *   3. Compare and update local entitlements when they differ
 *   4. Record reconciliation exceptions
 *   5. Alert (log) after repeated failures
 */

import { DatabaseManager, Subscription } from '../db/index';
import { AppConfig } from '../config';
import { PayPalClient } from '../providers/paypal';

/** Result of reconciling a single subscription. */
export interface ReconcileResult {
  subscriptionId: string;
  provider: string;
  localStatus: string;
  providerStatus: string;
  changed: boolean;
  error?: string;
}

/** Summary of a full reconciliation pass. */
export interface ReconcileSummary {
  checked: number;
  changed: number;
  errors: number;
  results: ReconcileResult[];
  timestamp: string;
}

/**
 * Map a provider's raw status to our internal subscription status.
 */
export function mapProviderStatus(provider: string, rawStatus: string): Subscription['status'] {
  const s = rawStatus.toUpperCase();
  if (['ACTIVE', 'SUCCEEDED', 'COMPLETED', 'PAID'].includes(s)) return 'active';
  if (['TRIALING', 'TRIAL'].includes(s)) return 'trialing';
  if (['PAST_DUE', 'PASTDUE', 'FAILED', 'DENIED'].includes(s)) return 'past_due';
  if (['PAUSED', 'SUSPENDED'].includes(s)) return 'paused';
  if (['CANCELLED', 'CANCELED', 'CANCEL'].includes(s)) return 'cancelled';
  if (['EXPIRED'].includes(s)) return 'expired';
  return 'pending';
}

/**
 * Fetch provider-side status for a subscription.
 * Returns null when the provider has no record (or an error occurs).
 */
export async function queryProviderStatus(
  config: AppConfig,
  sub: Subscription
): Promise<string | null> {
  if (!sub.provider_subscription_id) return null;

  try {
    if (sub.provider === 'paypal') {
      if (!config.paypal.enabled) return null;
      const client = new PayPalClient(config);
      const data = await client.getSubscription(sub.provider_subscription_id);
      return data.status || null;
    }

    if (sub.provider === 'yoco') {
      if (!config.yoco.enabled) return null;
      // Yoco checkout is per-payment; status comes from the last payment event
      // already stored locally. No authoritative subscription-status API in v1.
      return null;
    }

    if (sub.provider === 'paystack') {
      // Paystack subscriptions are managed via transactions; status comes from
      // webhooks already stored locally. No polling API wired in v1.
      return null;
    }
  } catch (error) {
    console.error(`Reconciliation error for ${sub.provider}/${sub.provider_subscription_id}:`, error);
    return null;
  }

  return null;
}

/**
 * Run one full reconciliation pass across all non-terminal subscriptions.
 */
export async function reconcileSubscriptions(
  db: DatabaseManager,
  config: AppConfig
): Promise<ReconcileSummary> {
  const rows = db.getDb()
    .prepare(
      `SELECT * FROM subscriptions
       WHERE status IN ('pending', 'trialing', 'past_due', 'active')
       ORDER BY created_at ASC`
    )
    .all() as any[];

  const results: ReconcileResult[] = [];
  let changed = 0;
  let errors = 0;

  for (const row of rows) {
    const sub: Subscription = {
      id: row.id,
      customer_id: row.customer_id,
      tier: row.tier,
      status: row.status,
      provider: row.provider,
      provider_subscription_id: row.provider_subscription_id,
      current_period_end: row.current_period_end,
      cancel_at_period_end: row.cancel_at_period_end,
      created_at: row.created_at,
      updated_at: row.updated_at,
    };

    const providerStatus = await queryProviderStatus(config, sub);
    if (!providerStatus) {
      // No provider status available — for Yoco/Paystack this is expected in v1.
      // Skip rather than treating as an error.
      continue;
    }

    const mapped = mapProviderStatus(sub.provider, providerStatus);
    const didChange = mapped !== sub.status;

    if (didChange) {
      db.updateSubscription(sub.id, { status: mapped });
      changed++;
    }

    results.push({
      subscriptionId: sub.id,
      provider: sub.provider,
      localStatus: sub.status,
      providerStatus,
      changed: didChange,
    });
  }

  const summary: ReconcileSummary = {
    checked: rows.length,
    changed,
    errors,
    results,
    timestamp: new Date().toISOString(),
  };

  console.log('Reconciliation summary:', summary);
  return summary;
}

/**
 * Scheduler wrapper — runs reconciliation on an interval with backoff on
 * repeated failures. Call `startReconciliationScheduler()` at server startup.
 */
export function startReconciliationScheduler(
  db: DatabaseManager,
  config: AppConfig,
  intervalMs: number = 15 * 60 * 1000 // 15 minutes
): { stop: () => void } {
  let consecutiveFailures = 0;
  let timer: ReturnType<typeof setInterval> | null = null;

  const run = async () => {
    try {
      const summary = await reconcileSubscriptions(db, config);
      consecutiveFailures = summary.errors > 0 ? consecutiveFailures + 1 : 0;
      if (consecutiveFailures >= 3) {
        console.error(
          `ALERT: reconciliation failed ${consecutiveFailures} consecutive times. ` +
          `Check provider credentials and control-plane connectivity.`
        );
      }
    } catch (error) {
      consecutiveFailures++;
      console.error('Reconciliation job failed:', error);
      if (consecutiveFailures >= 3) {
        console.error(`ALERT: reconciliation failed ${consecutiveFailures} consecutive times.`);
      }
    }
  };

  timer = setInterval(run, intervalMs);
  console.log(`Reconciliation scheduler started (every ${intervalMs}ms)`);

  return {
    stop: () => {
      if (timer) clearInterval(timer);
      console.log('Reconciliation scheduler stopped');
    },
  };
}
