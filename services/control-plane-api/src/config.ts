/**
 * r3mac Control Plane API Configuration
 * Environment variables for Yoco and PayPal integration.
 *
 * Required environment variables:
 *   PAYSTACK_SECRET_KEY - Paystack webhook verification
 *   YOCO_SECRET_KEY - Yoco API secret key
 *   YOCO_WEBHOOK_SECRET - Yoco webhook signature secret
 *   PAYPAL_CLIENT_ID - PayPal API client ID
 *   PAYPAL_CLIENT_SECRET - PayPal API client secret
 *   PAYPAL_WEBHOOK_ID - PayPal webhook ID for verification
 *   PAYPAL_API_BASE - PayPal API base URL (sandbox or live)
 *   SERVER_BASE_URL - Public URL of this API (for checkout redirects)
 */

export interface ProviderConfig {
  enabled: boolean;
  sandbox: boolean;
}

export interface YocoConfig extends ProviderConfig {
  secretKey: string;
  webhookSecret: string;
  apiBase: string;
  checkoutBase: string;
}

export interface PayPalConfig extends ProviderConfig {
  clientId: string;
  clientSecret: string;
  webhookId: string;
  apiBase: string;
}

export interface AppConfig {
  port: number;
  baseUrl: string;
  paystackSecretKey: string;
  yoco: YocoConfig;
  paypal: PayPalConfig;
  databasePath: string;
}

function getBool(env: string | undefined, defaultValue: boolean): boolean {
  if (env === undefined) return defaultValue;
  return env.toLowerCase() === 'true' || env === '1';
}

function getString(env: string | undefined, defaultValue: string): string {
  return env ?? defaultValue;
}

export function loadConfig(): AppConfig {
  const paystackSecretKey = process.env.PAYSTACK_SECRET_KEY;
  if (!paystackSecretKey) {
    throw new Error('PAYSTACK_SECRET_KEY environment variable is required');
  }

  const yocoSecretKey = process.env.YOCO_SECRET_KEY;
  const yocoWebhookSecret = process.env.YOCO_WEBHOOK_SECRET;
  const yocoEnabled = !!(yocoSecretKey && yocoWebhookSecret);

  const paypalClientId = process.env.PAYPAL_CLIENT_ID;
  const paypalClientSecret = process.env.PAYPAL_CLIENT_SECRET;
  const paypalWebhookId = process.env.PAYPAL_WEBHOOK_ID;
  const paypalEnabled = !!(paypalClientId && paypalClientSecret && paypalWebhookId);

  const paypalApiBase = getString(
    process.env.PAYPAL_API_BASE,
    'https://api-m.sandbox.paypal.com'
  );

  return {
    port: parseInt(getString(process.env.PORT, '3000'), 10),
    baseUrl: getString(process.env.SERVER_BASE_URL, 'http://localhost:3000'),
    paystackSecretKey,
    yoco: {
      enabled: yocoEnabled,
      sandbox: getBool(process.env.YOCO_SANDBOX, true),
      secretKey: yocoSecretKey ?? '',
      webhookSecret: yocoWebhookSecret ?? '',
      apiBase: getString(
        process.env.YOCO_API_BASE,
        'https://api.yoco.com'
      ),
      checkoutBase: getString(
        process.env.YOCO_CHECKOUT_BASE,
        'https://checkout.yoco.com'
      ),
    },
    paypal: {
      enabled: paypalEnabled,
      sandbox: getBool(process.env.PAYPAL_SANDBOX, true),
      clientId: paypalClientId ?? '',
      clientSecret: paypalClientSecret ?? '',
      webhookId: paypalWebhookId ?? '',
      apiBase: paypalApiBase,
    },
    databasePath: getString(
      process.env.DATABASE_PATH,
      './data/r3mac-control-plane.db'
    ),
  };
}
