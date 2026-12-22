/**
 * Manifest-driven pricing — r3mac Control Plane
 *
 * Single server-side source of truth for tier pricing and billability.
 * Never trusts amounts sent by the browser. Derived from the canonical
 * scripts/r3mac_manifest.json (price_label + price_type).
 */

import fs from 'node:fs';
import path from 'node:path';

export interface TierPricing {
  tier: string;
  priceLabel: string;
  priceType: string | null;
  billable: boolean;
  amountZAR: number | null;
  amountKobo: number | null;
}

let cachedPricing: Record<string, TierPricing> | null = null;

function defaultManifestPath(): string {
  // From services/control-plane-api at runtime, or src/services in tests.
  const candidates = [
    process.env.MANIFEST_PATH,
    '../../scripts/r3mac_manifest.json',
    path.join(__dirname, '../../../../scripts/r3mac_manifest.json'),
  ].filter(Boolean) as string[];

  for (const candidate of candidates) {
    if (fs.existsSync(candidate)) return candidate;
  }
  return candidates[candidates.length - 1];
}

/**
 * Parse a ZAR amount from a manifest price_label such as "R249 / month".
 * Returns null for "Free / One-Time Setup" or "Custom Fleet".
 */
export function parseZARAmount(label: string): number | null {
  const match = label.match(/R\s*([\d,]+(?:\.\d{2})?)/i);
  if (!match) return null;
  const value = parseFloat(match[1].replace(/,/g, ''));
  return Number.isFinite(value) && value > 0 ? value : null;
}

/**
 * Load tier pricing from the canonical manifest. Cached after first load;
 * pass forceReload=true to refresh after a manifest update.
 */
export function loadPricing(manifestPath?: string, forceReload = false): Record<string, TierPricing> {
  if (cachedPricing && !forceReload) return cachedPricing;

  const resolved = manifestPath || defaultManifestPath();
  const manifest = JSON.parse(fs.readFileSync(resolved, 'utf-8'));
  const pricing: Record<string, TierPricing> = {};

  for (const [tier, spec] of Object.entries(manifest.tiers || {}) as Array<[string, any]>) {
    const label: string = spec.price_label || '';
    const amountZAR = parseZARAmount(label);
    pricing[tier] = {
      tier,
      priceLabel: label,
      priceType: spec.price_type || null,
      billable: amountZAR !== null,
      amountZAR,
      amountKobo: amountZAR !== null ? Math.round(amountZAR * 100) : null,
    };
  }

  cachedPricing = pricing;
  return pricing;
}

/** Whether a tier has a concrete hosted-checkout price in the manifest. */
export function isBillableTier(tier: string): boolean {
  return loadPricing()[tier]?.billable === true;
}

/** Server-side ZAR amount for a billable tier (throws for non-billable). */
export function getTierAmountZAR(tier: string): number {
  const info = loadPricing()[tier];
  if (!info || !info.billable || info.amountZAR === null) {
    throw new Error(`Tier '${tier}' is not billable via hosted checkout (${info?.priceLabel || 'unknown tier'})`);
  }
  return info.amountZAR;
}

/** Server-side kobo amount for a billable tier (throws for non-billable). */
export function getTierAmountKobo(tier: string): number {
  return Math.round(getTierAmountZAR(tier) * 100);
}
