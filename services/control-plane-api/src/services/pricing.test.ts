/**
 * Manifest-driven Pricing Tests
 */

import { parseZARAmount, loadPricing, isBillableTier, getTierAmountZAR, getTierAmountKobo } from './pricing';
import path from 'node:path';

const manifestPath = path.join(__dirname, '../../../../scripts/r3mac_manifest.json');

describe('parseZARAmount', () => {
  it('should parse plain ZAR amounts', () => {
    expect(parseZARAmount('R249 / month')).toBe(249);
    expect(parseZARAmount('R499 / month')).toBe(499);
  });

  it('should parse amounts with commas and decimals', () => {
    expect(parseZARAmount('R1,499 / month')).toBe(1499);
    expect(parseZARAmount('R99.50 / month')).toBe(99.5);
  });

  it('should return null for non-billable labels', () => {
    expect(parseZARAmount('Free / One-Time Setup')).toBeNull();
    expect(parseZARAmount('Custom Fleet')).toBeNull();
    expect(parseZARAmount('')).toBeNull();
  });
});

describe('loadPricing', () => {
  const pricing = loadPricing(manifestPath, true);

  it('should mark student and agency non-billable', () => {
    expect(pricing.student.billable).toBe(false);
    expect(pricing.student.priceLabel).toBe('Free / One-Time Setup');
    expect(pricing.agency.billable).toBe(false);
    expect(pricing.agency.priceLabel).toBe('Custom Fleet');
  });

  it('should mark personal and business billable with manifest amounts', () => {
    expect(pricing.personal.billable).toBe(true);
    expect(pricing.personal.amountZAR).toBe(249);
    expect(pricing.personal.amountKobo).toBe(24900);
    expect(pricing.business.amountZAR).toBe(499);
    expect(pricing.business.amountKobo).toBe(49900);
  });

  it('should report price_type from manifest', () => {
    expect(pricing.student.priceType).toBe('one_time');
    expect(pricing.personal.priceType).toBe('one_time_plus_updates');
    expect(pricing.business.priceType).toBe('setup_plus_support');
    expect(pricing.agency.priceType).toBe('monthly_management');
  });

  it('should return cached pricing on subsequent calls', () => {
    expect(loadPricing()).toBe(pricing);
  });
});

describe('billability helpers', () => {
  beforeAll(() => loadPricing(manifestPath, true));

  it('should identify billable tiers', () => {
    expect(isBillableTier('personal')).toBe(true);
    expect(isBillableTier('business')).toBe(true);
    expect(isBillableTier('student')).toBe(false);
    expect(isBillableTier('agency')).toBe(false);
    expect(isBillableTier('unknown')).toBe(false);
  });

  it('should return server-side amounts for billable tiers', () => {
    expect(getTierAmountZAR('personal')).toBe(249);
    expect(getTierAmountKobo('business')).toBe(49900);
  });

  it('should throw for non-billable and unknown tiers', () => {
    expect(() => getTierAmountZAR('student')).toThrow('not billable');
    expect(() => getTierAmountKobo('agency')).toThrow('not billable');
    expect(() => getTierAmountZAR('unknown')).toThrow('not billable');
  });
});
