/**
 * Provider-Neutral Billing Routes
 *
 * Unified API for creating checkouts and subscriptions across providers.
 * The client only specifies a tier and provider — the server handles
 * all provider-specific details.
 */

import { DatabaseManager } from '../db/index';
import { AppConfig } from '../config';
import { Router } from 'express';
import { createYocoCheckout } from '../providers/yoco';
import { createPayPalSubscription } from '../providers/paypal';
import { isBillableTier, loadPricing } from '../services/pricing';

export function billingRouter(db: DatabaseManager, config: AppConfig): Router {
  const router = Router();

  /**
   * POST /api/billing/checkout
   * Body: { "tier": "personal", "provider": "yoco" }
   * Returns: { "checkoutUrl": "..." }
   */
  router.post('/checkout', async (req, res) => {
    const { tier, provider } = req.body as {
      tier?: string;
      provider?: string;
    };

    if (!tier || !provider) {
      return res.status(400).json({ error: 'Missing tier or provider' });
    }

    const validTiers = ['student', 'personal', 'business', 'agency'];
    if (!validTiers.includes(tier)) {
      return res.status(400).json({ error: 'Invalid tier' });
    }

    const validProviders = ['yoco', 'paypal'];
    if (!validProviders.includes(provider)) {
      return res.status(400).json({ error: 'Invalid provider' });
    }

    // Non-billable tiers (Free Student, Custom Fleet Agency) are not sold via hosted checkout.
    if (!isBillableTier(tier)) {
      const pricing = loadPricing()[tier];
      return res.status(400).json({
        error: 'Tier is not available via hosted checkout',
        tier,
        price_label: pricing?.priceLabel,
        price_type: pricing?.priceType,
      });
    }

    // Check provider is enabled
    if (provider === 'yoco' && !config.yoco.enabled) {
      return res.status(503).json({ error: 'Yoco is not configured' });
    }
    if (provider === 'paypal' && !config.paypal.enabled) {
      return res.status(503).json({ error: 'PayPal is not configured' });
    }

    // Generate a unique internal reference
    const reference = `r3mac-${provider}-${tier}-${Date.now()}-${cryptoRandomBytes(8)}`;

    try {
      if (provider === 'yoco') {
        const result = await createYocoCheckout(config, tier, reference);
        return res.status(200).json({
          checkoutUrl: result.checkoutUrl,
          checkoutId: result.checkoutId,
          provider: 'yoco',
          tier,
          reference,
        });
      }

      if (provider === 'paypal') {
        // For PayPal, we need a customer email
        const { customerEmail } = req.body as { customerEmail?: string };
        if (!customerEmail) {
          return res.status(400).json({ error: 'customerEmail is required for PayPal' });
        }

        const result = await createPayPalSubscription(config, tier, customerEmail);
        return res.status(200).json({
          approvalUrl: result.approvalUrl,
          subscriptionId: result.subscriptionId,
          provider: 'paypal',
          tier,
          reference,
        });
      }
    } catch (error) {
      console.error(`Billing checkout error (${provider}):`, error);
      return res.status(500).json({ error: 'Checkout creation failed' });
    }

    return res.status(500).json({ error: 'Unknown error' });
  });

  /**
   * POST /api/billing/paypal/subscription
   * Body: { "tier": "personal", "customerEmail": "user@example.com" }
   * Returns: { "approvalUrl": "...", "subscriptionId": "..." }
   */
  router.post('/paypal/subscription', async (req, res) => {
    const { tier, customerEmail } = req.body as {
      tier?: string;
      customerEmail?: string;
    };

    if (!tier || !customerEmail) {
      return res.status(400).json({ error: 'Missing tier or customerEmail' });
    }

    if (!config.paypal.enabled) {
      return res.status(503).json({ error: 'PayPal is not configured' });
    }

    const validTiers = ['student', 'personal', 'business', 'agency'];
    if (!validTiers.includes(tier)) {
      return res.status(400).json({ error: 'Invalid tier' });
    }

    if (!isBillableTier(tier)) {
      return res.status(400).json({
        error: 'Tier is not available via hosted checkout',
        tier,
        price_label: loadPricing()[tier]?.priceLabel,
      });
    }

    try {
      const result = await createPayPalSubscription(config, tier, customerEmail);
      return res.status(200).json({
        approvalUrl: result.approvalUrl,
        subscriptionId: result.subscriptionId,
        provider: 'paypal',
        tier,
        customerEmail,
      });
    } catch (error) {
      console.error('PayPal subscription error:', error);
      return res.status(500).json({ error: 'Subscription creation failed' });
    }
  });

  /**
   * GET /api/billing/entitlements/:customerId
   * Returns the current entitlements derived from the subscription database.
   * Used by the SwiftUI app to refresh state after returning from a hosted checkout.
   */
  router.get('/entitlements/:customerId', (req, res) => {
    const customerId = req.params.customerId;
    if (!customerId) {
      return res.status(400).json({ error: 'Missing customerId' });
    }
    const entitlements = db.syncEntitlements(customerId);
    return res.status(200).json(entitlements);
  });

  /**
   * GET /api/billing/providers
   * Returns list of enabled providers and their configuration status.
   */
  router.get('/providers', (_req, res) => {
    return res.status(200).json({
      providers: {
        yoco: {
          enabled: config.yoco.enabled,
          sandbox: config.yoco.sandbox,
        },
        paypal: {
          enabled: config.paypal.enabled,
          sandbox: config.paypal.sandbox,
        },
      },
      tiers: ['student', 'personal', 'business', 'agency'],
    });
  });

  return router;
}

function cryptoRandomBytes(length: number): string {
  const crypto = require('node:crypto');
  return crypto.randomBytes(length).toString('hex');
}
