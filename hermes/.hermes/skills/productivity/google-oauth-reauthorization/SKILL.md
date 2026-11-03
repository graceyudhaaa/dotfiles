---
name: google-oauth-reauthorization
description: "Use for Google OAuth reauthorization."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [google, oauth, gmail, authentication, reauthorization, troubleshooting]
---

# Google OAuth Reauthorization

## Purpose

Restore access when a Google Workspace or personal Gmail integration reports an expired, revoked, missing, or insufficient OAuth credential. This skill covers interactive Hermes MCP authentication and local setup-script flows, while keeping the account and scope boundary explicit.

## Workflow

1. Identify the exact Google account and service required. For personal finance receipt imports, use the personal read-only Gmail connection and the configured personal account; never silently substitute the work connection.
2. Check whether the failure is authentication, authorization, or application logic. Authentication errors require consent again; insufficient-permission errors may require revoking the old token before consenting to upgraded scopes.
3. Start the authentication flow using the integration's supported mechanism. For Hermes personal Google Workspace MCP, use its `start_google_auth` flow with `service_name=gmail` and the exact account address. Do not invent credentials or copy tokens into notes.
4. Complete the Google consent screen in the browser, signing into the exact requested account. If the OAuth callback lands on localhost or displays a localhost connection error after approval, treat that as an expected callback handoff and follow the integration's instructions for completing the exchange.
5. Retry the original read-only operation after consent. For a scheduled import, rerun the specific cron job rather than assuming the failed run will resume automatically.
6. Verify the downstream result, not only the OAuth prompt: confirm the service can read data, the expected date range was searched, and the application produced its expected output.
7. For incremental imports, verify that the checkpoint advances only after successful downstream writes and verification. Authentication failures must leave the prior checkpoint and source data unchanged.
8. Report the distinction between a scheduler execution marked `completed` and a business operation that actually succeeded. A job can complete cleanly by handling an authentication failure without importing anything.

## Account and scope safety

- Keep personal and work Google connections separate.
- Request only the service scopes needed by the integration; Gmail receipt imports should remain read-only.
- Never persist authorization URLs containing temporary state, authorization codes, refresh tokens, client secrets, or account-sensitive message content.
- If Google returns `access_denied`, check whether the OAuth app is in testing and the account is registered as a test user; do not weaken security controls to bypass the error.

## Verification checklist

- [ ] Exact account confirmed.
- [ ] Required service and scopes identified.
- [ ] Consent completed in the browser.
- [ ] Original operation retried.
- [ ] Downstream data/output verified.
- [ ] Checkpoint or durable state changed only after success.
- [ ] No credentials or temporary authorization values persisted.

## Supporting reference

See `references/hermes-personal-gmail-reauth.md` for the Hermes-specific reauthorization sequence and the observed cron/import verification pattern.

## Common pitfalls

- Treating a scheduler status of `completed` as proof that the import succeeded.
- Reauthorizing the wrong Google account because the browser was already signed into another account.
- Assuming the OAuth browser redirect alone proves that the application exchanged and stored the token.
- Updating an incremental checkpoint after authentication failed or before output verification.
- Using a general Workspace connection for a personal mailbox.
