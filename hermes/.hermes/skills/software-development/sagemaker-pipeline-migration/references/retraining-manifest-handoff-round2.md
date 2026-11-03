# Retraining round-2 lessons: archive-root fallback, manifest handoff helper, re-upsert contract

Follow-up lessons from iterating on a retraining training step AFTER the
initial `Invalid S3 URI: None` fix. Complements
`references/retraining-manifest-handoff-and-iteration.md`.

## Two mounted layouts — the resolver must check both fallback locations

The training channel can be mounted from two different producers with two
different layouts:

- refit-step recent output: `manifest.json` + `transformers/user_transformer.json`
  (transformers nested under a `transformers/` subdirectory);
- existing-artifacts/archive mode: the archive prefix is mounted directly, so
  `user_transformer.json` / `ad_transformer.json` sit at the CHANNEL ROOT next
  to `manifest.json`.

The resolver must check `artifacts_path/transformers/<name>.json` first, then
`artifacts_path/<name>.json`, and return the ACTUAL resolved path (not always
the nested one) — otherwise the training entry point feeds a nonexistent path
into the transformer constructors. The error message must name the location
actually checked. Real-world transcript:

```
ValueError: Manifest field 'user_transformer' is not a valid S3 URI and no
transformer is mounted at /opt/ml/input/data/artifacts/transformers/user_transformer.json
```

...when the archive layout (files at channel root) was in play. Add a
regression test with transformer JSONs at the channel root + `None` manifest
fields, and one asserting the error mentions the checked location when neither
exists.

## The explicit manifest handoff: `populate_transformer_uris`

Field-ownership contract for the retraining manifest:

- get-user-data initializes `user_transformer` / `ad_transformer` to `null`
  (downstream-produced fields);
- the ads-embedding step copies the manifest verbatim (fills only
  `keys`/`embeddings`);
- the refit step is the ONLY producer that may populate the transformer fields.

So when a user reports "the manifest still has no transformer path", first
check whether the refit step actually RAN. A settings-driven skip mode that
omits the refit step from the graph leaves every produced manifest with `null`
transformer fields BY DESIGN — re-enable the step (flag → false) rather than
chasing the manifest. A user-pasted manifest with populated `keys`/`embeddings`
but `null` transformers is the get-user-data/embedding output, not a bug in the
refit writer.

Make the handoff explicit with a tested helper in the refit task:

```python
def populate_transformer_uris(manifest, *, s3_output_uri, prefix) -> dict:
    # manifest["user_transformer"] = f"{prefix}/user_transformer.json"
    # manifest["ad_transformer"]   = f"{prefix}/ad_transformer.json"
    # preserve every other field; prefix is the recent or YYYY/MM archive prefix
```

`write_artifacts` calls it for both the recent and archive manifests instead of
inline assignment. Regression test: feed the exact user-provided manifest (null
transformer fields, real chunk/keys/embeddings values) and assert both URIs are
populated and unrelated fields are untouched.

## Re-upsert is required after ANY training-code change

For `TrainingStep(estimator=PyTorch(entry_point=..., source_dir=...))`, the
training source is bundled from the checkout AT PIPELINE-BUILD TIME
(`shutil.copytree(root_dir / "gandalf", training_source_dir / "gandalf")`
inside `build_pipeline()`), NOT baked into the container image. Consequences:

- a code fix to `train.py` / a helper it imports only reaches the training
  container after `upsert_pipeline()` is re-run; re-running the same execution
  or only rebuilding the image still ships the OLD code;
- when a user pastes a traceback after a fix, diff it against the pre-fix code:
  identical line numbers/messages with a timestamp matching the earlier run
  means the job ran the old bundled source, not a regression in the fix. Ask
  whether the pipeline was re-upserted and whether the traceback is from a new
  execution before re-opening the fix.

## Verification discipline for conditional pipelines (round 2)

- When the `Pipeline(steps=[...])` list becomes a ternary (`[...] if flag else
  [...]`), AST tests must assert BOTH branches (`ast.IfExp` → `.body` and
  `.orelse`), not just one. Pin the configured flag value in settings and
  assert the branch that is active for the current environment.
- Baseline-failure discipline: after re-enabling steps, run the failing subset
  against a `git stash` baseline to prove failures pre-date the change (e.g.
  opensearch utility tests failed identically before and after).
