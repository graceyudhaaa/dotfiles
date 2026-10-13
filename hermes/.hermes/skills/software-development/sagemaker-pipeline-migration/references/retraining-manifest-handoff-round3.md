# Retraining round-3 lessons: keep the skip mode on and insert the producer step

Session-corrected workflow. Round-2 advice said "re-enable the step (flag ->
false)". The user corrected this explicitly: keep `use_existing_artifacts = true`
and INSERT the missing producer (refit) into the skip-mode graph so training
depends on it. Flipping the mode off re-runs every expensive upstream step;
inserting the producer re-runs only the missing piece.

## Graph: existing-artifacts mode with refit-before-training

```
steps = [RefitTransformersStep, RetrainModelStep, ExportOnnxModelsStep]
        (get-users-data + ads-embedding omitted)
```

RefitTransformersStep (`depends_on=[]`):

- `--manifest-uri`: `{existing_artifacts_uri}/manifest.json` (the STATIC archive
  manifest — not the get-user-data recent output);
- `--manifest-input-path`: `/opt/ml/processing/input/artifact/manifest.json`;
- base transformers: `default_user_transformer.json` / `default_ad_transformer.json`
  (unchanged; the archive manifest may still carry null transformer fields);
- `ProcessingInput` source: `{existing_artifacts_uri}/` ->
  `/opt/ml/processing/input/artifact`, plus the shared transformers prefix;
- `artifact_recent_output` -> `retraining/artifacts/recent/`; the refit task's
  `populate_transformer_uris` writes the manifest WITH transformer URIs into
  this recent output, alongside the refitted JSONs.

RetrainModelStep:

- `ads_embedding` channel: STATIC `{existing_artifacts_uri}/` (keys.npy /
  embeddings.npy also exist in the archive prefix);
- `artifacts` channel: `refit_transformers_step.properties...artifact_recent_output`
  — an UNCONDITIONAL property reference, not the static prefix. The mounted
  manifest must carry the populated transformer URIs;
- `depends_on = [refit_transformers_step]` (full mode adds the embedding step).

ExportOnnxModelsStep: `transformers` input -> refit recent output (NOT the
static `.../transformers/` prefix). Once a producer step is in the graph,
downstream steps reference its output, not the static prefix.

## Verification refinements for built-graph probes

- Accessing `step.arguments` on a ProcessingStep ALSO stages/uploads its code
  (`_include_code_in_inputs` -> `_upload_code` -> default bucket) — the same
  offline hazard as `pipeline.definition()`. Read `step.job_arguments` (a plain
  list, no side effects) instead.
- SageMaker pipeline variables (`Properties`, `Expression`) raise `TypeError`
  on `str()`/print. Inspect `.expr`; its repr carries the wiring, e.g.
  `{'Get': "Steps.RefitTransformersStep.ProcessingOutputConfig.Outputs['artifact_recent_output'].S3Output.S3Uri"}`.
- `step.depends_on` holds step OBJECTS; compare
  `[d.name for d in step.depends_on]`.
- ProcessingInput exposes no public `.config`/`.source` in SDK v2: read
  `getattr(i, "source", None)` or `i.__dict__.get("source") or i.__dict__.get("_source")`.
- A static-string channel appears as a plain `str`; a step-output channel
  appears as a `Properties` object — assert on type/`.expr`, never a string
  suffix like `endswith("Step/")`.

## Decision rule for "consumer sees a missing manifest field"

1. Identify the step that OWNS the field (only refit may populate transformer
   URIs; extraction and embedding both write nulls by design).
2. If that step is absent from the current mode's graph (skip/existing mode),
   insert it with static inputs and a recent output — do not flip the mode off.
3. Rewire the consumer's channel + `depends_on` to the inserted step's output.
4. Keep the flag on; it is the fast iteration loop until validation passes.
