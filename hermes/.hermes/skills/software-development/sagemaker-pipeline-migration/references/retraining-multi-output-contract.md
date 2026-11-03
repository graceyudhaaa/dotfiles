# Retraining multi-output contract

Use this contract when one SageMaker Processing task retrieves user data and produces multiple downstream artifacts.

## Local layout

Use one stable Processing output root and separate logical trees:

```text
/opt/ml/processing/output/
  users_data/recent/
  users_data/archive/YYYY/MM/
  ads_data/recent/all_ads_text.parquet
  ads_data/archive/YYYY/MM/all_ads_text.parquet
  artifact/recent/manifest.json
  artifact/archive/YYYY/MM/manifest.json
```

The retrieval task receives `/opt/ml/processing/output` as its root, derives the business-month archive partition at runtime, and writes both recent and archive copies.

## S3 layout

The corresponding prefixes are:

```text
retraining/users_data/recent/
retraining/users_data/archive/YYYY/MM/
retraining/ads_data/recent/
retraining/ads_data/archive/YYYY/MM/
retraining/artifact/recent/
retraining/artifact/archive/YYYY/MM/
```

`all_ads_text.parquet` belongs only under `ads_data`; `manifest.json` belongs only under `artifact`. Each manifest should make both handoffs explicit: recent/archive user-data chunk URIs and recent/archive ad-text URIs. For a manifest stored under the archive tree, its primary `chunks` and `all_ads_text` fields should point to archive objects; the recent manifest points to recent objects.

## ProcessingOutput graph contract

Declare separate named `ProcessingOutput`s for each logical tree and for both recent/archive branches. If the task manually uploads data with an integration uploader, do not rely on ProcessingOutput to upload the same data. Write a small completion marker after manual uploads into every declared source directory so the ProcessingOutput still provides graph/output visibility without duplicating the payload. Downstream inputs should consume the recent output property and retain explicit `depends_on` relationships.

## Verification

Test all of the following with a fixed clock and an injected uploader:

- user chunks exist in recent and `YYYY/MM` archive trees;
- `all_ads_text.parquet` exists in both `ads_data` trees;
- `manifest.json` exists in both `artifact` trees;
- uploader destinations use the six expected recent/archive prefixes;
- each manifest's primary references match its own recent/archive location;
- every declared ProcessingOutput source is created, including empty-data runs via completion markers.
