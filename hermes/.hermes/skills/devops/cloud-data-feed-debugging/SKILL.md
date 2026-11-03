---
name: cloud-data-feed-debugging
description: "Use when partitioned cloud data feeds fail."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [cloud, data-pipeline, parquet, duckdb, debugging, partitions]
    related_skills: [systematic-debugging, project-reconnaissance]
---

# Cloud Data-Feed Debugging

Diagnose failures at the boundary between an upstream extraction and a cloud-hosted, partitioned file feed. The goal is to distinguish an empty or delayed partition from authentication, schema, path-contract, and query failures, then harden the reader without hiding real operational errors.

## When to use

Use when a scheduled or batch pipeline reads S3/GCS/Azure files by date/hour partition and reports errors such as “no files found,” “needs at least one file,” or an equivalent reader failure. Use especially when the upstream query appears successful but an enrichment or secondary feed fails.

## Investigation workflow

1. Read every occurrence of the deepest reader error and count repeated failures. Extract the exact bucket, prefix, partition, and glob from the error rather than inferring them from the job name.
2. Trace the runtime path from scheduler and container image to entrypoint, extraction, feed-reader call, and fallback/merge behavior. Confirm the deployed source and image are the ones being inspected.
3. Verify the boundary inputs: upstream row count, generated window start/end, timezone conversion, partition date calculation, and the exact list of file globs.
4. Classify the failure before changing code:
   - missing/empty partition: authenticated listing returns zero objects;
   - authentication/authorization: listing or object access is denied or cannot resolve credentials;
   - path contract: objects exist under a different prefix, extension, or date convention;
   - schema/content: files exist but cannot be parsed or lack required columns.
5. Build a tight offline reproduction with a nonexistent glob. Also test a mixed set containing an existing fixture and a missing partition; the latter catches readers that fail when any one supplied glob is absent.
6. Form ranked, falsifiable hypotheses and test one variable at a time. Do not classify a permission failure as an empty result merely because both occur before rows are returned.

## Safe reader hardening

If an absent partition is a valid condition for the pipeline’s time window:

- Authenticate the reader connection/client before enumerating files.
- Resolve each glob with the same authenticated filesystem mechanism used for reads.
- Pass only matched files to the parquet reader; do not pass unmatched globs to readers that fail on zero matches.
- Return a typed empty result when the entire window has no matching files, allowing the caller’s documented fallback (for example, retain the upstream description) to execute.
- Keep authentication, schema, and object-read exceptions fatal unless the application explicitly defines a safe recovery for them.
- Do not assume an `allow_missing_files` option exists. Check the pinned library version and run a minimal probe before relying on it.

For DuckDB, a connection-scoped S3 secret must be configured before `glob(?)` or `read_parquet` against S3. `glob(?)` can enumerate matching paths; use the resulting paths as the `read_parquet` input. Preserve connection cleanup with `try/finally`.

## Test-first regression coverage

Before production code changes, add one minimal test for the exact missing-partition behavior and run it RED. Implement the smallest guard, then run it GREEN. Retain or add coverage for:

- existing files are still read;
- a mix of existing and missing partitions reads the existing files;
- a completely empty window returns the expected columns and dtypes;
- deduplication and delete semantics are unchanged;
- the caller’s fallback remains intact when the feed is empty.

Use focused tests first, then the canonical suite. Report collection blockers separately from failures introduced by the change. Keep static lint/type checks separate from tests.

## Deployment and reporting boundaries

A local regression test proves reader behavior only; it does not prove that the deployed image contains the fix or that the production bucket has the expected partitions. Keep deployment and AWS execution explicit and separate. Report the exact changed files, test commands, exit status, pre-existing blockers, and whether production was touched.

See `references/missing-partition-data-feeds.md` for the DuckDB probe, diagnosis checklist, and regression-test shape.

## Common pitfalls

- Treating SDK deprecation or pandas connection warnings as the fatal cause when a later traceback identifies the real failure.
- Passing a list containing unmatched date globs directly to `read_parquet`.
- Using a reader option that is not supported by the pinned library version.
- Silently swallowing access-denied or schema errors as “no data.”
- Fixing the feed reader without checking the caller’s fallback and merge semantics.
- Claiming production remediation from local tests or an unverified deployment.
