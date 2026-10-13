# Retraining manifest handoff and step-iteration mode

Session-derived contract notes for retraining pipelines whose manifest is
produced by one step, enriched by a middle step, and consumed by a training
step. Covers the `None` manifest-field crash, the fallback resolver, and the
temporary "skip the long prerequisite steps" validation mode.

## The failure mode: `Invalid S3 URI: None`

A retraining manifest is a living document. The producer initializes
downstream-produced fields to `None`:

- `get_user_data` writes `"user_transformer": null, "ad_transformer": null`
  (they are filled by the refit step later in the pipeline).
- the ads-embedding step copies the manifest verbatim and only fills
  `keys` / `embeddings` — the transformer fields stay `None`.
- the training step then does `download_s3_file(manifest["user_transformer"], ...)`
  and dies with `ValueError: Invalid S3 URI: None`.

The same "copied manifest still has stale `None` fields" pattern can hit any
downstream consumer (embedding step, export step). Any step that reads a
manifest field it did not itself write must tolerate `None`/missing values.

## The resilient fix: validate-then-fallback resolver

Extract a small pure helper in the image package (NOT in the training script,
which is heavy and not import-safe):

```python
def resolve_transformer_paths(manifest, *, artifacts_path, download_file):
    # per field in ("user_transformer", "ad_transformer"):
    #   if value is a valid s3:// URI -> download_file(uri, destination)
    #   elif local destination exists (artifacts_path/transformers/<name>.json)
    #        -> use it (mounted by the upstream step)
    #   else -> raise ValueError with both missing sources named
```

Rules that make it robust:

- Validate the URI with `urlparse`: `scheme == "s3"`, non-empty netloc, non-empty
  path. `None`, `""`, and `not-a-uri` all take the fallback branch.
- `destination.parent.mkdir(parents=True, exist_ok=True)` before the download so
  the resolver owns path creation (unit tests use a lambda downloader).
- The fallback path is the same directory the refit step already publishes to,
  so the training job prefers freshly refitted JSONs over re-downloading when
  the manifest is stale.

Test matrix for the resolver (all offline, no boto3): valid URI → downloads to
`artifacts/transformers/`; `None` fields + mounted files → uses mounted files
and download is never called; malformed URI + mounted files → same fallback.

## Temporary "skip the long prerequisite steps" validation mode

When the user wants to iterate on ONE step (usually training) without re-running
expensive upstream steps, add a settings-driven mode instead of deleting steps:

```toml
[stg.retraining]
use_existing_artifacts = true
existing_artifacts_uri = "s3://gandalf-stg/retraining/artifacts/archive/2026/08/"
```

Pipeline behavior when the flag is on:

- the target step's `TrainingInput`s mount the static prefix for ALL channels
  (e.g. `ads_embedding` and `artifacts` both → `existing_artifacts_uri`), instead
  of `step.properties.ProcessingOutputConfig.Outputs["..."]...` references;
- `depends_on` for the target step becomes `[]`;
- the upstream steps are still CONSTRUCTED (so the else-branch property
  references stay valid) but are OMITTED from the `Pipeline(steps=[...])` list;
- downstream steps that referenced a skipped step's output are rewired to the
  static prefix (e.g. export step's transformers input → `.../transformers/`).

The archive `YYYY/MM` manifest is the right source for this mode: it is
append-only across runs, so it still carries the full field set (chunks + keys +
embeddings + transformers) even after the recent prefix was overwritten by a
partial run. Verify the exact archive path with the user before hardcoding a
month.

Keep the flag environment-scoped and temporary; default (off) path must remain
byte-identical to the old full pipeline. Prod must not inherit the flag.

## Offline verification of the built pipeline (no AWS, no uploads)

`build_pipeline()` with faked secrets works offline; serializing the definition
does NOT:

- `Pipeline.definition()` (and `.to_json()`) triggers a REAL upload of the
  training source tar.gz to the output bucket (`tar_and_upload_dir`) — with fake
  credentials this fails with `S3UploadFailedError`/`InvalidAccessKeyId`. Never
  call it in an offline probe.
- `PipelineSession()` raises `ValueError: Must setup local AWS configuration
  with a region` unless `AWS_DEFAULT_REGION`/`AWS_REGION` are set; with fakes,
  also set `AWS_ACCESS_KEY_ID`/`AWS_SECRET_ACCESS_KEY`.

Side-effect-free verification instead: fake `get_secret_sagemaker` /
`get_secret_config` on the pipeline module, call `build_pipeline()`, then inspect
the constructed objects:

```python
[step.name for step in pipeline.steps]                      # graph membership
step.inputs["artifacts"].config["DataSource"]["S3DataSource"]["S3Uri"]  # TrainingInput source
step.depends_on                                              # dependency wiring
# ProcessingInput exposes NO public .config/.source — read getattr(i, "source")
# or i.__dict__.get("source") / ("_source")
```

Assert: exact step list for the flag on/off, exact channel URIs, empty
`depends_on` when skipping, and downstream static-prefix rewiring. Report as
ad-hoc verification, run from the repo venv, and clean up the probe file.

## AST contract tests for conditional step lists

Once the `Pipeline(steps=[...])` list becomes conditional (`[...] if flag else [...]`),
AST-based tests must handle `ast.IfExp`:

```python
steps = _pipeline_steps_expression()   # the `steps=` keyword value
assert isinstance(steps, ast.IfExp)
[ast.unparse(e) for e in cast(ast.List, steps.body).elts]    # flag-on list
[ast.unparse(e) for e in cast(ast.List, steps.orelse).elts]  # flag-off list
```

`ast.unparse` normalizes whitespace but not indentation inside string
literals — when asserting exact source snippets of ternaries, copy the
indentation from the real file (a 4-space mismatch fails). Assert the else-branch
property reference (`else step.properties...`) rather than a bare
`step.properties` substring, since the property may legitimately appear in the
else branch.
