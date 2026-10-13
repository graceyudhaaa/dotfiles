# Recent/Archive Artifact Layouts for Retraining Pipelines

Working pattern validated on the Gandalf SageMaker retraining pipeline
(gandalf-sagemaker, branch DWH-6032). Apply when a Processing step must
publish artifacts to BOTH a stable `recent/` prefix (downstream training /
serving consume this) AND a monthly `archive/YYYY/MM/` prefix (audit trail).

## Target S3 layout (user-specified contract)

```
s3://<bucket>/retraining/artifacts/recent/{ad_transformer,user_transformer,manifest}.json
s3://<bucket>/retraining/artifacts/archive/YYYY/MM/{ad_transformer,user_transformer,manifest}.json
```

- The S3 prefix is **`artifacts` (plural)**. A singular `artifact/` prefix is a
  typo in this codebase family and produces hard-to-read 404s: the manifest and
  data chunks download fine, then `HeadObject` 404s on the transformer keys.
- Local Processing output root mirrors it: `/opt/ml/processing/output/artifact/`
  containing `recent/` and `archive/YYYY/MM/`. The directory name being singular
  is fine; the S3 prefix is what must match the real bucket keys.
- Archive partition format is `YYYY/MM` (monthly), computed at runtime in the
  task with a timezone-aware clock (`Asia/Jakarta`), never hardcoded in the
  graph. Keep the graph passing a stable root only.

## Step wiring that makes it work

1. Task writes to both `output_dir/recent/` and `output_dir/archive/YYYY/MM/`
   (one `write_artifacts`-style helper looping over the two targets, reusing
   the same computed fit results for both so recent and archive are identical).
2. The ProcessingStep declares TWO `ProcessingOutput`s pointing at the same
   mounted root:
   - `artifact_recent_output` → source `/opt/ml/processing/output/artifact/recent`
     → destination `.../retraining/artifacts/recent/`
   - `artifact_archive_output` → source = settings-backed
     `retraining.artifacts_archive_output_dir` (`/opt/ml/processing/output/artifact/archive`)
     → destination `.../retraining/artifacts/archive/`
   Settings-backed sources keep hardcoded container paths out of pipeline.py
   and let tests assert `"retraining.xxx_output_dir"` strings instead.
3. Downstream steps (training `TrainingInput`, export `ProcessingInput`) consume
   `...artifact_recent_output...S3Output.S3Uri` — never the old flat
   `transformers_output`. Export expects the refitted JSONs at the root of the
   mounted dir, so pointing it at the recent output keeps `user_transformer.json`
   / `ad_transformer.json` at the root it reads.
4. Wire the ordering dependency (`depends_on=[get_users_data_step]`) when the
   step reads a manifest produced by an upstream step's output. Re-enable the
   full step list in `Pipeline(...)` when done debugging — a single commented
   step left in the definition breaks the ordered-steps contract test and means
   the deployed pipeline silently runs only that step.

## Refitting base transformer JSONs: split updates per config

A shared dict of fitted-attr updates CANNOT be applied to both base JSONs:
each transformer config contains only its own named entries
(`ad_category_encoder` in ad_transformer.json, `user_previous_prices` in
user_transformer.json), and the exporter raises
`Transformer '<name>' not found in ...` when a name is missing.

- Load each base config once, filter the update dict to names present in that
  config (`_fitted_updates_for(results, config_path)`), then apply.
- Parameter updates (e.g. `user_previous_prices.categories`) go only to the
  user config; fitted-attr updates go per-config.
- Prefer passing the config as a dict through the `update_multiple_*_in_json`
  helpers and writing with a local `_write_transformer_json` (json.dump indent=2,
  mkdir parents) rather than relying on the helper's print-statement side
  effects.

## Test pattern (two-sided contract)

- **Task behavior test** (`test_write_artifacts_publishes_recent_and_monthly_archive`):
  call `write_artifacts` with fixture base JSONs + a manifest, assert BOTH
  `out/recent/` and `out/archive/YYYY/MM/` contain the updated transformers with
  the right fitted attrs/params, and assert the returned path mapping keys.
- **Pipeline source contract test** (`test_refit_transformers_step_passes_required_s3_uris`):
  slice the `refit_transformers_step = ...` AST/source region and assert the
  exact f-string fragments: manifest URI under `/retraining/artifacts/recent/`,
  output dir from settings, `output_name="artifact_recent_output"` /
  `"artifact_archive_output"`, recent destination with `s3_output_uri` (no
  `.rstrip('/')` if the setting has no trailing slash — assert the literal
  source, not an idealized version), archive destination with rstrip.
- **Downstream wiring test**: assert training/export reference
  `artifact_recent_output` and that `transformers_output` no longer appears
  anywhere in the source.
- Assert the negative: `/retraining/artifact/` (singular) appears nowhere in
  pipeline.py or the retraining tasks. This is what catches the typo class.

## Verification checklist

- The recent/archive contract applies to EVERY artifact leg, including the
  final model handoff: `models/recent/` + `models/YYYY/MM/` (five files:
  user_tower.onnx, ad_tower.onnx, user_transformer.json, ad_transformer.json,
  training_manifest.json). Pitfall found 2026-08-28: the export task drifted to
  publishing ONLY `models/YYYY/MM/final/` (monthly + unagreed `final/` nesting,
  no `models/recent/` at all) while the data/transformer legs stayed compliant.
  Grep the export task/tests for `recent` when verifying; if zero references
  appear, the models leg is not publishing the stable handoff pointer.
  A single ProcessingOutput rooted at the models output dir works: the task
  writes `recent/` and `YYYY/MM/` itself and the recursive upload carries both.
- The final `training_manifest.json` must carry the training run context, not
  just `schema_version`/`final_files`: it is merged from the model archive's
  `training_manifest.json` (run_id, batch_size, epochs, max_batches,
  user_feature_dim, ad_feature_dim, embedding_dim, learning_rate). Pitfall
  found 2026-08-28: the export task previously wrote only the two handoff keys,
  silently dropping all training metadata. Verify by reading the merged
  manifest from the tar.gz and asserting the training fields survive into both
  the recent and monthly copies and the uploaded final manifest.
- Focused suite green (`pytest tests/pipelines/retraining/`), then full suite;
  report pre-existing failures separately (verify by stashing the diff and
  re-running the failing files on the base commit).
- `uvx ruff check` on changed files (fall back to uvx when ruff is not a
  declared project dep); only NEW findings need fixing — separate pre-existing
  findings (e.g. BLE001/RUF010 in untouched files) in the report.
- `uvx ty check` — unused `# ty:ignore` comments in untouched files are
  pre-existing; don't "fix" code you didn't touch.
- `py_compile` + `git diff --check` before finishing.
