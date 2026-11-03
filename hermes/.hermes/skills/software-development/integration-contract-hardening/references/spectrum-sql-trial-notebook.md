# Spectrum SQL trial notebook recipe

Use this recipe when comparing a multi-source extraction against Spectrum/Iceberg tables without changing the production extractor.

## Session contract

Spectrum-backed temporary tables are session-scoped. Open one Redshift connection and use it for:

1. `DROP TABLE IF EXISTS` and source materialization.
2. Intermediate ranking and previous-event materialization.
3. Stage-level count queries.
4. Final feature read.
5. Explicit connection close.

A helper that opens a new connection for every query cannot read a temp table created by an earlier call.

## Platform-preserving source shape

Materialize each source with an explicit discriminator and `UNION ALL`:

```sql
SELECT 'android' AS platform, <explicit columns>
FROM spectrum_iceberg_livesync_autos_pii.dc_android_super
UNION ALL
SELECT 'ios' AS platform, <same explicit columns>
FROM spectrum_iceberg_livesync_autos_pii.dc_ios_super
UNION ALL
SELECT 'pwa' AS platform, <same explicit columns>
FROM spectrum_iceberg_livesync_autos_pii.dc_web_super;
```

Carry `platform` through active-user joins, window partitions, previous-event joins, and final ranking. Partitioning only by user can mix histories when an identity occurs on multiple platforms.

## Stage diagnostics

Check each boundary:

```sql
SELECT platform, COUNT(*) AS rows,
       COUNT(DISTINCT parameters_user_id) AS users
FROM <stage>
GROUP BY platform
ORDER BY platform;
```

For a minimum-history condition such as `HAVING COUNT(previous_item) >= 2`, also count users with at least three ranked events. Rows surviving source and dimension joins can still disappear at previous-event aggregation.

## Display traps

A global unordered `LIMIT 10` is not a platform-coverage test. It can return ten Android rows from a valid Android/iOS/PWA result. Remove it while diagnosing, or use deterministic ordering and balanced per-platform sampling. Do not relax the production minimum-history rule merely to make a platform visible; label any relaxed threshold as test-only.

## Notebook safety

Resolve credentials through the repository helper or environment. Do not embed credentials in notebook cells. Keep warehouse execution claims separate from offline notebook JSON/Python compilation checks. Record the exact notebook path and whether live execution was performed.
