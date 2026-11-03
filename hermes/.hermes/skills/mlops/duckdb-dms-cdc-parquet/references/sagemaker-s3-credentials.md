# DuckDB S3 credentials inside SageMaker processing containers

## Symptom (DWH-5812, frodo ads DMS enrichment)

```
HTTPException: HTTP Error: HTTP GET error reading
's3://doppler-olxid-prd-dms-transactionaldb/in/panamera_olxid/ads/2026/07/29'
in region 'ap-southeast-1' (HTTP 403 Forbidden)
AccessDenied: Access Denied
Authentication Failure - this is usually caused by invalid or missing credentials.
* No credentials are provided.
LINE 16:         FROM read_parquet(?, union_by_name = true)
```

Fired from `read_parquet(?, ...)` via DuckDB httpfs, while every boto3-based
call in the same SageMaker job (Redshift, Athena, SageMaker) succeeds.

## Why

- The SageMaker processing container gets its role credentials through the
  boto3 credential chain: env vars, shared config, ECS container
  credentials, EC2 instance metadata.
- DuckDB's httpfs has its own secret store. Without a stored secret it
  sends ANONYMOUS (unsigned) S3 requests -> 403.
- `CREATE SECRET (TYPE S3, PROVIDER CREDENTIAL_CHAIN)` does NOT help on
  SageMaker: DuckDB's `credential_chain` covers env vars and ~/.aws config
  only — it has no ECS/instance-metadata provider. The docs' "credentials
  are picked up automatically" claim does not hold for container roles.
- "No credentials are provided" is DuckDB's own message about its secret
  store being empty. It does NOT mean the container has no AWS credentials.

## Working fix

Register a temporary secret resolved through boto3 (the same chain the rest
of the pipeline uses), then read. Called only when the reader owns the
connection; caller-supplied connections stay untouched.

```python
import boto3
import duckdb

S3_REGION = "ap-southeast-1"

def configure_dms_s3(con: duckdb.DuckDBPyConnection) -> None:
    creds = boto3.Session(region_name=S3_REGION).get_credentials()
    if creds is None:  # local dev without AWS setup: no-op, 403 surfaces
        return
    con.execute(
        "CREATE OR REPLACE SECRET dms_s3 "
        "(TYPE s3, KEY_ID ?, SECRET ?, SESSION_TOKEN ?, REGION ?)",
        [creds.access_key, creds.secret_key, creds.token, S3_REGION],
    )
```

Notes:

- Parameterized `CREATE OR REPLACE SECRET` (bound `?` placeholders) is
  supported on duckdb >= 1.5.5 — verified by executing both the bound and
  literal forms on 1.5.5.
- `CREATE OR REPLACE` makes repeated calls idempotent; the secret is
  temporary (in-memory, connection-scoped), so it cannot leak to disk.
- The temporary secret also never persists into `~/.duckdb/stored_secrets`
  (persistent secrets are stored unencrypted — avoid them with real keys).
- IAM requirements are unchanged: `s3:GetObject` + `s3:ListBucket` for the
  bucket; cross-account buckets additionally need a bucket policy.

## Regression-testing the fix without AWS

Fake the boto3 side, keep the real DuckDB SQL:

- `monkeypatch.setattr(boto3, "Session", FakeSession)` where
  `FakeSession.get_credentials()` returns an object with
  `access_key` / `secret_key` / `token`.
- Capture `con.execute(sql, params)` calls with a stub connection; assert
  the exact secret SQL string and the resolved credential values.
- Second test: `get_credentials() -> None` must be a no-op (no execute
  calls), not an exception.
- Keep the existing local-fixture tests (real parquet files) untouched —
  they exercise the query itself and must still pass.

## Diagnostic shortcut

If a DuckDB `read_parquet('s3://...')` raises 403 while boto3 calls in the
same container work, the fix is always the secret registration above —
check secret storage first, IAM policy second.
