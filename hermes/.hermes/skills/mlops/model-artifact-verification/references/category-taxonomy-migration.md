# Category taxonomy migration for fixed model schemas

Use this checklist when a platform has legacy deep-slug category values, a requested display-name taxonomy, and production consumers that cannot be broken.

## Recommended contract

Separate these concepts:

- Platform catalog: all valid platform categories and stable IDs.
- Mapping table: versioned source representations to canonical display names.
- Model vocabulary: the ordered categories included in one trained model schema.
- Raw field: original source value retained for auditability.
- Canonical field: mapped value consumed by model transformers.
- Mapping status: mapped, already-canonical, unmapped, null, or ambiguous.

Do not treat adding a category to the platform catalog as automatically adding a feature to a trained model. Adding a model category changes the feature width and requires a new schema version and retraining.

## Mapping behavior

1. Prefer stable category IDs as mapping keys; use slugs only as a fallback.
2. Preserve the raw source value unchanged.
3. Map recognized deep-slugs to the canonical display name.
4. Leave an already-canonical display name unchanged in the canonical field.
5. Do not feed an unrecognized raw slug into an encoder that also receives display names. Route it through an explicit unknown/unmapped policy and emit a coverage metric.
6. Treat many-to-one mappings as an approved information-loss decision.
7. Preserve exact punctuation and grouping. A value such as `Sepeda, Skuter & Aksesoris` is one category when configured as one literal.

Example:

```text
category_raw       = elektronik-gadget-handphone
category_canonical = Handphone
mapping_status     = mapped
```

For an unrecognized value:

```text
category_raw       = future-platform-slug
category_canonical = NULL
mapping_status     = unmapped
```

## Rollout modes

Use explicit schema modes rather than implicit environment behavior:

```text
legacy:
  existing production model, transformer, and feature builders

canonical-v2:
  new ordered display-name vocabulary and newly trained artifacts
```

Keep production on `legacy` until online feature builders, model-serving transformers, and downstream consumers support `canonical-v2`. Staging can validate the canonical mode, but staging success does not prove production compatibility.

Publish model, user transformer, ad transformer, mapping version, and training manifest as one immutable bundle. Include a schema fingerprint derived from ordered vocabularies and relevant converter parameters.

## Expansion workflow

When another team requests a new category:

1. Add or verify the value in the platform catalog and mapping table.
2. Measure source coverage and confirm the business mapping.
3. Decide whether the current model vocabulary should include it.
4. If included, create a new model schema version; never mutate a trained vocabulary in place.
5. Retrain every affected tower and regenerate all matching transformers.
6. Validate per-block and final user/ad widths, feature order, and transformer-to-ONNX parity.
7. Deploy the model and transformers atomically with rollback artifacts.
8. Keep the previous schema available until serving and downstream migration is verified.

## Query/data-pipeline checks

For SQL that resolves source IDs through a dimension table, retain the stable ID and expose both raw/source and canonical values where feasible. Track:

- total input rows;
- mapped rows;
- already-canonical rows;
- unmapped/null rows;
- ambiguous rows;
- rows excluded by the model vocabulary;
- distinct raw and canonical values.

Do not allow a `LEFT JOIN` plus a model-vocabulary filter to silently make mapping failures look like ordinary data sparsity. Alert on unexpected mapping coverage changes.

## Verification gates

Before publishing:

- source-to-canonical mapping has exact set and many-to-one reviews;
- null, unknown, already-canonical, and legacy-slug fixtures are tested;
- raw values are preserved;
- canonical values are the only category values passed to model encoders;
- ordered category/source vocabularies are serialized;
- legacy and canonical artifacts cannot be mixed;
- user/ad transformed widths equal ONNX input widths;
- mapping version and schema fingerprint match across model, transformers, and manifest;
- production mode remains legacy until explicit migration approval.
