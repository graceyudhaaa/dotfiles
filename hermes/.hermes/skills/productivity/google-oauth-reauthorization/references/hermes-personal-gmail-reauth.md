# Hermes Personal Gmail Reauthorization

## Observed sequence

1. The receipt cron job invoked `mcp__google_workspace_personal__search_gmail_messages` for `emmanuelgrace005@gmail.com`.
2. The tool returned an OAuth-required response and opened (or supplied) a Google authorization URL.
3. Start the personal Gmail flow explicitly with the personal MCP authentication tool when automatic authentication did not complete:

```text
start_google_auth(
  service_name="gmail",
  user_google_email="emmanuelgrace005@gmail.com"
)
```

4. Approve the consent screen while signed into the exact account. A localhost redirect or post-approval localhost error can be normal for the callback handoff.
5. Rerun the original cron job:

```text
hermes cron run <job_id>
```

## Verification pattern

Do not infer import success from the scheduler's `completed` status. Read the cron run report and verify the downstream artifact. For an incremental receipt import, confirm that Gmail search succeeded, fetched/deduplicated/new counts are present, the affected `YYYY-MM` report and transaction notes exist, and the checkpoint advanced only after file verification. On authentication failure, the prior checkpoint should remain unchanged and no ledger files should be written.

## Security notes

Use the personal read-only connection only. Do not save OAuth URLs, authorization codes, tokens, or client secrets in the vault or skill files. If the wrong Google account is active in the browser, switch accounts before consenting.
