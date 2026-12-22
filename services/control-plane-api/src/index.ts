#!/usr/bin/env node
/**
 * r3mac Control Plane API - Entry Point
 *
 * Express server with:
 * - Paystack webhook handling (existing)
 * - Yoco checkout + webhook handling (Phase 1)
 * - PayPal subscription + webhook handling (Phase 1)
 * - Provider-neutral billing API (Phase 2)
 */

import express from 'express';
import dotenv from 'dotenv';
import { loadConfig } from './config';
import { DatabaseManager } from './db';
import { handlePaystackWebhook } from './webhooks/paystack';
import { yocoRouter } from './providers/yoco';
import { paypalRouter } from './providers/paypal';
import { billingRouter } from './routes/billing';
import { startReconciliationScheduler } from './jobs/reconcile';

dotenv.config();

const config = loadConfig();

// Initialize database and load canonical manifest entitlements
const db = new DatabaseManager(config.databasePath);
const manifestPath = process.env.MANIFEST_PATH || '../../scripts/r3mac_manifest.json';
db.loadManifestEntitlements(manifestPath);

// Create Express app
const app = express();

// Health check
app.get('/health', (_req, res) => {
  res.json({ status: 'ok', service: 'r3mac-control-plane-api' });
});

// Raw body middleware for webhook routes (needed for signature verification)
app.use('/api/webhooks/yoco', express.raw({ type: '*/*' }));
app.use('/api/webhooks/paypal', express.raw({ type: '*/*' }));

// JSON body parsing for non-webhook routes
app.use(express.json());

// Routes
app.use('/api/webhooks/yoco', yocoRouter(db, config));
app.use('/api/webhooks/paypal', paypalRouter(db, config));
app.use('/api/billing', billingRouter(db, config));
app.use('/webhook/paystack', handlePaystackWebhook as express.RequestHandler);

// 404 handler
app.use((_req, res) => {
  res.status(404).json({ error: 'Not found' });
});

// Error handler
app.use((err: Error, _req: express.Request, res: express.Response, _next: express.NextFunction) => {
  console.error('Unhandled error:', err);
  res.status(500).json({ error: 'Internal server error' });
});

// Start server
const server = app.listen(config.port, () => {
  console.log(`r3mac Control Plane API listening on port ${config.port}`);
  console.log(`  Yoco enabled: ${config.yoco.enabled}`);
  console.log(`  PayPal enabled: ${config.paypal.enabled}`);
  console.log(`  Database: ${config.databasePath}`);
});

// Start periodic reconciliation of local vs provider subscription state.
const reconciler = startReconciliationScheduler(db, config);

export { app, server, db, config, reconciler };

// Graceful shutdown
process.on('SIGTERM', () => {
  console.log('SIGTERM received, shutting down gracefully');
  reconciler.stop();
  server.close(() => {
    db.close();
    process.exit(0);
  });
});

process.on('SIGINT', () => {
  console.log('SIGINT received, shutting down gracefully');
  reconciler.stop();
  server.close(() => {
    db.close();
    process.exit(0);
  });
});
