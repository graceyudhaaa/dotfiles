# Spectrum/Iceberg query migration

## Durable lesson

A query that reuses a CTE over Spectrum/Iceberg external tables can fail during Redshift planning with an internal relation collision such as:

```text
SQL Error [XX000]: ERROR: Relation "...spectrum_iceberg...dc_android_super_..." already exists
```

The generated relation name is an internal Spectrum relation, not necessarily a physical table that the user created twice. A common trigger is a source CTE reused by multiple downstream CTEs; the optimizer inlines the source and registers the external relation repeatedly.

## Isolation sequence

Run each source independently first:

```sql
SELECT * FROM spectrum_iceberg_livesync_autos_pii.dc_android_super LIMIT 10;
SELECT * FROM spectrum_iceberg_livesync_autos_pii.dc_ios_super LIMIT 10;
SELECT * FROM spectrum_iceberg_livesync_autos_pii.dc_web_super LIMIT 10;
```

If these succeed but the combined CTE fails, the likely boundary is query planning/reuse rather than external-schema access.

## Materialization pattern

Use a session-scoped temporary table for a bounded sample:

```sql
DROP TABLE IF EXISTS tmp_sampled_platform_events;

CREATE TEMP TABLE tmp_sampled_platform_events AS
SELECT 'android' AS platform, <selected columns>
FROM spectrum_iceberg_livesync_autos_pii.dc_android_super
WHERE <sample predicate>
LIMIT 1000;

INSERT INTO tmp_sampled_platform_events
SELECT 'ios' AS platform, <selected columns>
FROM spectrum_iceberg_livesync_autos_pii.dc_ios_super
WHERE <sample predicate>
LIMIT 1000;

INSERT INTO tmp_sampled_platform_events
SELECT 'pwa' AS platform, <selected columns>
FROM spectrum_iceberg_livesync_autos_pii.dc_web_super
WHERE <sample predicate>
LIMIT 1000;
```

Run ranking, self-joins, and aggregations against the temporary table. Keep platform in user joins and window partitions if the original code queried each platform independently. This pattern is a multi-statement script and must be executed in one database session.

## Hourly schedule versus history window

An hourly job does not necessarily mean every predicate should use a one-hour window. For the Frodo user-event feature shape, use the previous hour to identify active users, then use the required historical window (the deployed query used seven days) to find enough previous events for ranking and `HAVING COUNT(previous_item) >= 2`. Restricting ranked events to the same hour can return only one platform even when all three external tables loaded correctly. Diagnose coverage at each stage:

```sql
SELECT platform, COUNT(*) FROM tmp_sampled_platform_events GROUP BY platform;
SELECT platform, COUNT(*) FROM active_users GROUP BY platform;
```

A platform present in the first result but absent from the second has no qualifying active users in the hour; a platform present in `active_users` but absent from the final result was removed by downstream joins, category filters, or the minimum-history condition.

## No-materialization fallback

If temporary tables are not permitted, retain separate platform statements and point their CTEs directly at the external tables:

```sql
WITH active_users AS (
    SELECT ...
    FROM spectrum_iceberg_livesync_autos_pii.dc_android_super
),
ranked_events AS (
    SELECT ...
    FROM spectrum_iceberg_livesync_autos_pii.dc_android_super
)
SELECT ...
LIMIT 10;
```

Avoid both of these Spectrum patterns:

- `FROM (SELECT 'android' AS platform, dc.* FROM external_table dc ...) pe`: derived wrappers over external tables can fail with `Expression is not supported by Spectrum`.
- `LIMIT` inside a derived subquery or CTE that refers to the external table: Redshift can fail with `A subquery that refers to a nested table cannot contain LIMIT clause`.

For a no-materialization sample, keep the source predicate on the direct external-table reference and apply the sample bound only where the target Redshift/Spectrum version accepts it—typically a direct top-level probe or final result. A final `LIMIT` bounds returned rows but may not bound external data scanned. Preserve platform-specific joins and window partitions when combining results in application code.
