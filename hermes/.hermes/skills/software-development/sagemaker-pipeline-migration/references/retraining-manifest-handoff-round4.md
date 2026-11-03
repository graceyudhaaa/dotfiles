# Retraining round-4 lessons: null-field resolvers, upsert-time source bundling, chunk-split truncation

Session lessons after round-3's refit-before-training graph was deployed and
exercised end-to-end. Three failures in sequence; each is a distinct,
recurring class of bug in SageMaker retraining jobs.

## 1. Training source is bundled at UPSERT time — not baked into the image

A training job's `train.py` (and the whole `gandalf/` package) reaches the
container through the pipeline definition, not the image:

```python
training_source_dir = Path(tempfile.mkdtemp(prefix="gandalf-training-source-"))
shutil.copytree(root_dir / "gandalf", training_source_dir / "gandalf", ...)
estimator = PyTorch(entry_point="train_entrypoint.py", source_dir=str(training_source_dir), ...)
```

SageMaker uploads that source bundle when the TRAINING JOB runs, but the
bundle is snapshotted from the working tree at pipeline-BUILD time. So:

- A code fix in `train.py` or a new helper module does NOT reach the job by
  rebuilding/pushing the image. You must re-run `python -m pipelines.<feature>.pipeline upsert`
  (or `upsert-and-start`) after the change; the upsert re-uploads the bundle.
- Diagnostic: a "new" traceback that is byte-identical to a previous one —
  same timestamp, same line numbers, same message — usually means the run did
  not contain your fix. Compare the traceback's line numbers/message against
  the CURRENT working tree: if they match the OLD committed code, the job ran
  a stale bundle. Check the deployment sequence before debugging further.
- The image still matters for dependencies (torch, sklearn, boto3) and for
  Processing-step task code; but training entrypoint changes are bundle-only.

## 2. Null manifest fields: multi-location resolver with priority order

The manifest schema initializes downstream-produced fields (`user_transformer`,
`ad_transformer`, `keys`, `embeddings`) to `null` in the extraction step, and
the embedding step copies the manifest verbatim. A consumer that does
`download_s3_file(manifest["user_transformer"], ...)` fails with
`Invalid S3 URI: None` the moment it reads a pre-refit manifest.

Durable fix (do NOT delete the strict error): a resolver that tries sources in
priority order and only raises when none exist:

1. manifest field when it is a valid `s3://` URI -> download;
2. file mounted in the channel under `<artifacts>/transformers/<file>`
   (refit recent layout);
3. file at the channel root `<artifacts>/<file>` (archive/existing-artifacts
   layout — the archive prefix has the JSONs at root next to manifest.json).

The resolver must RETURN the actually-resolved paths (root vs subdirectory can
differ), and the error message must name the exact path checked. Extract it
into an importable package module so it is unit-testable without importing
`train.py` (which has heavy module-level imports and side effects). Add a
regression test that replays the user's exact manifest (null transformer
fields) against each layout.

Key insight: a null field in a manifest is not necessarily a bug in the
consumer — it may mean the producing step is absent from the current mode's
graph (see round-3 reference for the insert-the-producer rule).

## 3. `int(len(chunks) * 0.8)` truncates to zero for small chunk counts

```python
train_chunks = chunk_uris[: int(len(chunk_uris) * 0.8)]   # BUG
```

With `chunk_count = 1` (a one-day staging window), `int(0.8) = 0`, so the
training split is empty and the job dies with
`RuntimeError: The training data produced no batches` — the manifest was fine,
the split was broken. Symptom looks like a data problem ("shouldn't the
batches be in the manifest?") but is a pure arithmetic bug.

Durable fix: a `split_chunk_uris(chunks)` helper that:

- guarantees `max(1, ...)` training chunks whenever any chunk exists;
- gives val/test `max(1, ceil(total * 0.1))` each (ceil, not int-truncation);
- is exhaustive and order-stable (`train + val + test == chunks`);
- raises `ValueError` on an empty chunks list instead of silently training on
  nothing.

Distribution for reference: total=1 -> 1/0/0, 3 -> 1/1/1, 10 -> 8/1/1,
90 (prd) -> 72/9/9. Note the staging consequence: with one chunk, validation
and test loaders are empty — inherent to the window, not a regression.

## General lesson: iterate failures in dependency order

This session's failure chain was transformer-URI resolution -> no-batches.
Each was fixed and re-run independently; the resolver fix had to be in the
bundle before the no-batches bug could even surface. When a training job fails,
classify the error by stage (input mount / manifest field / dataset
construction / loader iteration) and fix one stage at a time — do not bundle
fixes for different stages into one deployment.
