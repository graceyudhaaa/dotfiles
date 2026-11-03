# First-run bootstrap for SageMaker Feature Store ingestion

## When to suspect it

A brand-new pipeline run (the feature group was never created) fails at
startup, before any data work:

```
ResourceNotFound: ... can't find a FeatureGroup with name ads_v1_stg
  /opt/ml/processing/input/code/ingestion.py:31  athena = Athena(...)
  /opt/ml/code/frodo/utils/athena.py:29  self.iceberg_table_name = self._get_iceberg_table_name(...)
```

The wrapper's `__init__` calls `describe_feature_group` EAGERLY — before the
load step ever gets a chance to create the feature group.

## Why the create-if-missing logic is never reached (chicken-and-egg)

- The create-if-missing mechanism lives in the LOAD step (`SageMaker.ingest_data`:
  derive schema from the dataframe -> `fg.create(...)` -> wait for `Created`
  -> `ResourceInUse` fallback for concurrent creates).
- The schema comes from the DATAFRAME, so creation must happen AFTER the
  extract; the extract needs the metadata lookup (MAX(created_at) window);
  the lookup needs the feature group -> circular. The eager `__init__` lookup
  dies first, so the load step never runs.
- Resolution: make the PRE-EXTRACT metadata lookups lazy / None-tolerant
  instead of constructing a fake feature group.

## Fix pattern (first run == full-load mode)

1. Metadata wrapper: missing feature group -> `iceberg_table_name = None`
   (catch `ClientError` with `Error.Code == "ResourceNotFound"`; re-raise
   anything else so real infra failures stay loud). The timestamp getter
   returns `None` instead of raising.
2. Extract: `None` latest -> OMIT the incremental `ts >= ...` predicate
   (full extract). Keep the upper bound (`< DATE_TRUNC('hour', ...)`) always.
3. Enrichment reads: `None` -> bounded fallback window (e.g. now - 30 days)
   via a pure helper (`resolve_dms_window_start(latest, now=None,
   fallback_days=30)`), so first-run enrichment never scans full S3 history.
4. Load step: UNCHANGED — the existing create-if-missing now actually gets
   reached and creates the feature group from the dataframe schema.
5. Next hourly run: feature group exists -> incremental path, byte-identical
   to before.

## TDD notes

- Unit tests for "missing FG": `describe_feature_group.side_effect =
  ClientError({"Error": {"Code": "ResourceNotFound", ...}}, "DescribeFeatureGroup")`;
  assert construction succeeds, `iceberg_table_name is None`, the timestamp
  getter returns `None`, and the Athena query helper was NEVER called.
- First-run and incremental are SEPARATE behaviors — two tests: predicate
  ABSENT when latest is None; formatted predicate PRESENT when latest exists.
- Existing tests keep passing untouched: the old fixture (FG exists, table
  name mocked) still exercises the unchanged path.

## Session case (2026-08-28, frodo DWH-5812)

`ads_v1_stg` first run died with ResourceNotFound at `Athena(...)` before the
load step could create it. Fixed across `frodo/utils/athena.py`
(None-tolerant lookup), `frodo/ads/v1/extract.py` (omit predicate +
`resolve_dms_window_start`), `features/ads/v1/jobs/ingestion.py` (wiring);
load untouched. 5 new tests RED->GREEN, 30/30 suite green, MR !46.
