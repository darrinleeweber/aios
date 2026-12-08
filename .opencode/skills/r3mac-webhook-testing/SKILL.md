---
name: r3mac-webhook-testing
description: Guide signature, malformed-payload, duplicate-event, rate-limit, and subscription lifecycle tests for the Paystack handler.
---

# r3mac Webhook Testing Skill

Owns Paystack webhook handler tests in `services/control-plane-api/src/webhooks/paystack.test.ts`.

## Test Coverage Requirements

| Test Case | Expected Status | Description |
|-----------|-----------------|-------------|
| Valid signature | 200 | `timingSafeEqual` matches, event processed |
| Invalid signature | 401 | HMAC mismatch rejected |
| Signature length mismatch | 401 | `expected.length !== signature.length` → reject before `timingSafeEqual` |
| Rate limit >30/min per IP | 429 | IP-based rate limiting enforced |
| Duplicate `event_id` | 200 | Idempotent — same event_id processed once |
| Malformed payload | 400 | Invalid JSON body rejected |
| Missing signature header | 401 | `x-paystack-signature` absent → reject |

## Running Tests

```bash
cd services/control-plane-api
npm ci
npm test
```

### CI Environment Variable

```bash
PAYSTACK_SECRET_KEY=sk_test_ci_secret_key_1234567890 npm test
```

## Paystack `verifySignature` Requirements

The `verifySignature` function in `services/control-plane-api/src/webhooks/paystack.ts` must:

1. Read `x-paystack-signature` header
2. Compute HMAC-SHA512 of raw body using `PAYSTACK_SECRET_KEY`
3. **Length check first**: `if (expected.length !== signature.length) return false;` — prevents `timingSafeEqual` RangeError on mismatched lengths
4. Use `timingSafeEqual` for constant-time comparison
5. Return `true`/`false`

## Before Completing

- [ ] `npm test` passes (22/24 or 24/24)
- [ ] Invalid signature returns 401 (not 500 from RangeError)
- [ ] Rate limit test: >30 requests/min per IP returns 429
- [ ] Duplicate `event_id` returns 200 (idempotent)
- [ ] Malformed payload returns 400
- [ ] Missing signature header returns 401
- [ ] `PAYSTACK_SECRET_KEY` is set in CI environment
