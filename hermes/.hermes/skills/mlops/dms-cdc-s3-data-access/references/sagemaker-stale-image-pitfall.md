# SageMaker stale-image pitfall: job script vs baked package

Observed in a real feature-branch pipeline run (frodo/DWH-5812, 2026-08).

## Symptom

```
CHECK PATH: /opt/ml/processing/input/code/ingestion.py
Traceback (most recent call last):
  File "/opt/ml/processing/input/code/ingestion.py", line 8, in <module>
    from frodo.ads.v1.extract import extract_ads_data, format_extract_window
ImportError: cannot import name 'format_extract_window' from 'frodo.ads.v1.extract'
             (/opt/ml/code/frodo/ads/v1/extract.py)
```

## Root cause: two code paths with different freshness

1. `ProcessingStep.code="features/ads/v1/jobs/ingestion.py"` uploads the JOB
   SCRIPT fresh from wherever the pipeline definition was run (a feature
   branch, in this case). The script is therefore NEW.
2. The application PACKAGE (`frodo/`) is baked into the container image at
   build time: `COPY frodo /opt/ml/code/frodo/` in the Dockerfile. Nothing is
   mounted at runtime. The image is OLD.

Any new symbol imported by the fresh script but absent from the baked package
raises ImportError. Not a code bug — a deployment-skew bug. The same root
cause surfaces for new dependencies: a newly added runtime dep (e.g. duckdb)
is also missing until the image is rebuilt.

## Why feature branches always hit this

CI image-build rules typically bind tags to long-lived branches only
(frodo `.gitlab-ci.yml`):
- `build_docker_stg`: `$CI_COMMIT_BRANCH == "develop"` → `scarlet-mlops:frodo-stg`
- `build_docker_prd`: `$CI_COMMIT_BRANCH == "main"` → `scarlet-mlops:frodo`

Feature-branch MRs never trigger an image build, so a branch run always pairs
a new job script with the previous develop/main image.

## Fix paths

- Standard flow: review + merge the MR → CI rebuilds the env image
  (on_success on the target branch) → re-run the pipeline. The rebuild also
  pulls new deps via `uv sync --frozen --no-install-project --no-dev`.
- Test-branch-now (without merging): build + push the env tag from the branch:
  ```bash
  docker build \
    --build-arg UV_INDEX_GITLAB_USERNAME=<email> \
    --build-arg UV_INDEX_GITLAB_PASSWORD=<token> \
    -t <ecr>/scarlet-mlops:frodo-stg .
  aws ecr get-login-password --region ap-southeast-1 | docker login \
    --username AWS --password-stdin <ecr>
  docker push <ecr>/scarlet-mlops:frodo-stg
  ```
  Requires ECR push credentials and overwrites the shared tag — acceptable
  for stg, affects anyone running stg meanwhile.

## Prevention

- When a job script and a package drift, first determine which code lives in
  the image vs. which the ProcessingStep ships, then read the CI image-build
  rules before rerunning.
- List "rebuild Processing image" as an explicit deployment prerequisite on
  the MR from the start — the pipeline WILL fail without it (this was the
  second prerequisite, after the S3 bucket grant, and it did fail exactly as
  predicted).
