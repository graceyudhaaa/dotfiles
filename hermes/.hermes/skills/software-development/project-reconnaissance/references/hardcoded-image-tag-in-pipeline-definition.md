# Hardcoded image tag in the pipeline definition (image built, never used)

Distinct failure class from `sagemaker-image-version-skew.md`: there the
image predates the code; here the image is BUILT CORRECTLY and on time, but
the pipeline definition never references it.

## Diagnostic signature

- CI built and pushed the image successfully (build job green), yet the
  execution still fails with an ImportError of symbols added in the current
  branch (`cannot import name 'X' from '<pkg>' (/opt/ml/code/...)`).
- Job script is new (ProcessingStep `code=` uploaded per-run), baked package
  is old — classic skew symptom — but the image was rebuilt "first".
- The user asks "are you sure the settings reference the correct image tag?"
  That question is a strong hint: check CONFIG WIRING before concluding
  build timing.

## Root cause class

`pipeline.py` hardcodes the PROD tag (`image_uri="...:frodo"`) while
`settings.toml` defines env-specific tags (`[stg.image] ...:frodo-stg`,
`[prd.image] ...:frodo`). The pipeline ignores settings, so stg executions
run the stale prod image. Other pipelines in the same repo may already use
the right pattern (`image_uri=settings.get("image.image_uri")`); diff the
sibling feature pipelines.

## Evidence checklist (GitLab API, read-only, no AWS needed)

1. Check the pipeline definition's `image_uri` SOURCE: grep/AST for
   `settings.get` vs a hardcoded constant. An AST regression test asserts
   the ProcessorBuilder `image_uri` traces to `settings.get("image.image_uri")`
   (resolve assignment indirection, e.g. `IMAGE_URI = settings.get(...)`
   then `image_uri=IMAGE_URI`).
2. Verify the triggered CI pipeline actually CONTAINED a build job. Build
   jobs are often rule-gated: `if: '$CI_COMMIT_BRANCH == "develop"'` else
   `when: never` — on feature branches the job is silently ABSENT and the
   pipeline "passes" with only SAST. List jobs:
   `GET /projects/:id/pipelines/:pid/jobs` — presence and status of
   `build_docker_<env>` is the real signal, not pipeline status.
3. Compare job timings (`started_at`/`finished_at`) of build vs scheduler:
   scheduler jobs frequently use `needs: []`, which starts them IMMEDIATELY,
   ignoring stage ordering — the execution can launch while the push is
   still in flight.
4. Get the SageMaker execution ARN from the CI job TRACE
   (`GET /projects/:id/jobs/:jid/trace`, grep `Pipeline execution started:`)
   — proves which pipeline run spawned which execution, no AWS creds needed.

## Fix pattern (TDD)

- RED: AST test asserting `image_uri` resolves to `settings.get(...)` —
  fails on the hardcoded constant.
- GREEN: `image_uri = settings.get("image.image_uri")` (mirror the sibling
  pipeline that already does it).
- Verify resolution per env against the real settings.toml:
  `ENV=stg python -c "...print(c.get('image.image_uri'))"` for both envs.
- Sweep the repo for other hardcoded tags in sibling pipelines; report as
  follow-up, don't silently widen scope.

## Session case (2026-08-28, frodo DWH-5812)

Ads v1 ProcessorBuilder hardcoded `...:frodo`; `build_docker_stg` rebuilt
`:frodo-stg` post-merge but the ads pipeline never referenced it → ImportError
`format_extract_window`. Fixed via `settings.get("image.image_uri")` + AST
regression test; 24 tests green, ENV=stg/prd resolution verified.
