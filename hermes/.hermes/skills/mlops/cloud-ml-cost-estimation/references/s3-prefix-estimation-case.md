# S3 Prefix Estimate Case: Gandalf PRD Retraining

This case records a repeatable pattern, not a durable AWS price guarantee. Always refresh inventory, config, lifecycle, and Price List rates before reuse.

## Observed inputs

- Scope: `s3://gandalf-prd/retraining/`, S3 Standard, `ap-southeast-1`.
- Current-object listing returned 300 objects and `108,400,593,470` bytes (108.40 decimal GB / about 100.97 GiB).
- Comparable 90-day output measured about `36,127,047,323` bytes (36.127 decimal GB / 33.646 GiB) in both a date-partitioned archive set and a run-scoped immutable set.
- The source configuration used a 90-day PRD retrieval window. Task code wrote user chunks to recent, archive, and run-scoped locations; ads and artifact outputs likewise included archive/recent outputs plus run-specific copies.
- Versioning was suspended. The lifecycle configuration expired noncurrent versions but had no current-object expiration. Thus a stable recent key was expected to overwrite, while immutable run output remained and an archive in a new month was additional retained data.
- Regional AWS Price List query returned Standard S3 prices of USD 0.025/GB-month for the first 50 TB and USD 0.024/GB-month for the next 450 TB in Asia Pacific (Singapore). The bucket's exact billed tier position was not prefix-attributable, so both rates formed the forecast range.
- PUT request price returned USD 0.005 per 1,000 PUT/COPY/POST/LIST requests; GET/other returned USD 0.004 per 10,000 requests.

## New-month run calculation

For a run that writes into a new monthly archive partition:

```text
new archive copy                 ≈ 36.127 GB
new immutable run-scoped copy    ≈ 36.127 GB
stable recent keys               ≈ overwritten, not additional (versioning suspended)
total additional retained        ≈ 72.254 GB
storage at $0.024/GB-month       ≈ $1.734/month
storage at $0.025/GB-month       ≈ $1.806/month
```

The 270 explicit user-chunk PUTs (90 chunks x three targets) cost about USD 0.00135 at the listed PUT rate, before manifests/checkpoints and other requests. The overall request amount was estimated below one cent, not measured from access logs.

Projected prefix after this run: `108.401 + 72.254 ≈ 180.655 GB`; estimated total prefix storage is about USD 4.34–4.52 per full month at the same tier range. Current-prefix baseline at the same rates is about USD 2.60–2.71/month.

## Same-month run calculation

If the run uses the already populated archive month, the archive object keys are expected to be overwritten rather than added (assuming matching key names and suspended versioning). The only full durable increment is then the run-scoped copy:

```text
additional retained ≈ 36.127 GB
storage               ≈ $0.867–$0.903 per full month
```

Confirm partition/key overlap before applying this case. A different run key still creates a new immutable run prefix even when the archive month is reused.

## Boundaries

These are S3-prefix storage/request estimates only. They exclude SageMaker compute, Redshift, Bedrock, model handoff under `s3://gandalf-prd/models/`, and any other prefixes/services. Refresh outputs and prices for each forecast; the observed dataset size is a proxy for a future window, not a guarantee.