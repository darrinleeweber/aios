/**
 * Config Tests
 */

import { loadConfig } from './config';

const originalEnv = process.env;

beforeEach(() => {
  jest.resetModules();
  process.env = { ...originalEnv };
});

afterEach(() => {
  process.env = originalEnv;
});

function unsetProviderKeys() {
  delete process.env.YOCO_SECRET_KEY;
  delete process.env.YOCO_WEBHOOK_SECRET;
  delete process.env.PAYPAL_CLIENT_ID;
  delete process.env.PAYPAL_CLIENT_SECRET;
  delete process.env.PAYPAL_WEBHOOK_ID;
}

describe('loadConfig', () => {
  it('should throw when PAYSTACK_SECRET_KEY is missing', () => {
    delete process.env.PAYSTACK_SECRET_KEY;
    unsetProviderKeys();
    expect(() => loadConfig()).toThrow('PAYSTACK_SECRET_KEY environment variable is required');
  });

  it('should load with required Paystack key only', () => {
    process.env.PAYSTACK_SECRET_KEY = 'sk_test_abc123';
    unsetProviderKeys();
    delete process.env.PORT;
    delete process.env.SERVER_BASE_URL;
    delete process.env.DATABASE_PATH;

    const config = loadConfig();
    expect(config.paystackSecretKey).toBe('sk_test_abc123');
    expect(config.port).toBe(3000);
    expect(config.baseUrl).toBe('http://localhost:3000');
    expect(config.databasePath).toBe('./data/r3mac-control-plane.db');
    expect(config.yoco.enabled).toBe(false);
    expect(config.paypal.enabled).toBe(false);
  });

  it('should load Yoco config when credentials are provided', () => {
    process.env.PAYSTACK_SECRET_KEY = 'sk_test_abc123';
    process.env.YOCO_SECRET_KEY = 'sk_live_yoco_key';
    process.env.YOCO_WEBHOOK_SECRET = 'whsec_yoco_webhook';
    process.env.YOCO_SANDBOX = 'false';
    delete process.env.PAYPAL_CLIENT_ID;

    const config = loadConfig();
    expect(config.yoco.enabled).toBe(true);
    expect(config.yoco.secretKey).toBe('sk_live_yoco_key');
    expect(config.yoco.webhookSecret).toBe('whsec_yoco_webhook');
    expect(config.yoco.sandbox).toBe(false);
  });

  it('should load PayPal config when credentials are provided', () => {
    process.env.PAYSTACK_SECRET_KEY = 'sk_test_abc123';
    process.env.PAYPAL_CLIENT_ID = 'paypal_client_id';
    process.env.PAYPAL_CLIENT_SECRET = 'paypal_secret';
    process.env.PAYPAL_WEBHOOK_ID = 'wh_webhook_id';
    process.env.PAYPAL_SANDBOX = 'false';
    process.env.PAYPAL_API_BASE = 'https://api-m.paypal.com';
    delete process.env.YOCO_SECRET_KEY;

    const config = loadConfig();
    expect(config.paypal.enabled).toBe(true);
    expect(config.paypal.clientId).toBe('paypal_client_id');
    expect(config.paypal.clientSecret).toBe('paypal_secret');
    expect(config.paypal.webhookId).toBe('wh_webhook_id');
    expect(config.paypal.sandbox).toBe(false);
    expect(config.paypal.apiBase).toBe('https://api-m.paypal.com');
  });

  it('should parse PORT and SERVER_BASE_URL', () => {
    process.env.PAYSTACK_SECRET_KEY = 'sk_test_abc123';
    process.env.PORT = '4000';
    process.env.SERVER_BASE_URL = 'https://api.r3mac.ai';
    unsetProviderKeys();

    const config = loadConfig();
    expect(config.port).toBe(4000);
    expect(config.baseUrl).toBe('https://api.r3mac.ai');
  });

  it('should parse DATABASE_PATH', () => {
    process.env.PAYSTACK_SECRET_KEY = 'sk_test_abc123';
    process.env.DATABASE_PATH = '/tmp/test.db';
    unsetProviderKeys();

    const config = loadConfig();
    expect(config.databasePath).toBe('/tmp/test.db');
  });

  it('should default Yoco sandbox to true', () => {
    process.env.PAYSTACK_SECRET_KEY = 'sk_test_abc123';
    process.env.YOCO_SECRET_KEY = 'sk_live_yoco_key';
    process.env.YOCO_WEBHOOK_SECRET = 'whsec_yoco_webhook';
    delete process.env.YOCO_SANDBOX;
    delete process.env.PAYPAL_CLIENT_ID;

    const config = loadConfig();
    expect(config.yoco.sandbox).toBe(true);
  });

  it('should default PayPal sandbox to true', () => {
    process.env.PAYSTACK_SECRET_KEY = 'sk_test_abc123';
    process.env.PAYPAL_CLIENT_ID = 'paypal_client_id';
    process.env.PAYPAL_CLIENT_SECRET = 'paypal_secret';
    process.env.PAYPAL_WEBHOOK_ID = 'wh_webhook_id';
    delete process.env.PAYPAL_SANDBOX;
    delete process.env.YOCO_SECRET_KEY;

    const config = loadConfig();
    expect(config.paypal.sandbox).toBe(true);
  });
});
