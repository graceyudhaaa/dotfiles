---
name: gitlab-ci-pipeline-jobs
description: "Use when adding GitLab CI pipeline invocation jobs."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [gitlab, ci, cd, pipeline, trigger, deployment, verification]
    related_skills: [gitlab-mr-security-gate-remediation, requesting-code-review, git-rebase-integration]
---

# GitLab CI Pipeline Jobs

Use this skill when adding a GitLab CI job that invokes an application module,
upserts a managed pipeline, starts a workflow, or triggers a downstream process.
The goal is a small, explicit CI change that follows the repository's existing
runner, environment, and approval conventions.

## First inspect the existing CI contract

1. Read `.gitlab-ci.yml` before editing it.
2. Identify the existing stages, reusable templates, variables, `rules`, runner
   tags, and job command.
3. Inspect the invoked module or script to confirm the environment variable and
   command-line contract. Do not invent a separate trigger mechanism if the
   repository already uses a scheduler/upsert template.
4. Check the current branch and worktree before editing. Preserve unrelated
   local changes.

## Add a job by extending the established template

For a job that invokes a pipeline module, prefer the repository's shared job
template. A common pattern is:

```yaml
feature_pipeline_stg:
  extends: .scheduler_template
  variables:
    ENV: "stg"
    FEATURE: "feature_name"
    PIPELINE_MODULE: "pipeline"
  rules:
    - if: '$CI_PIPELINE_SOURCE == "merge_request_event" && $CI_MERGE_REQUEST_TARGET_BRANCH_NAME == "develop"'
      when: manual
    - if: '$CI_COMMIT_REF_NAME == "develop"'
      when: manual
    - when: manual
  tags:
    - stg
```

For production, use the same feature/module variables and the production
runner tag. Match the repository's existing production `rules` policy rather
than silently making production runnable from every branch. Manual jobs are the
safe default for actions that can upsert or start cloud pipelines.

## Environment and command alignment

- Set `ENV` to the exact value consumed by the configuration loader (`stg`,
  `prd`, or the repository's documented equivalent).
- Set `FEATURE` to the exact Python package/module directory.
- Set `PIPELINE_MODULE` to the exact module entry point, commonly `pipeline`.
- Confirm the template's command resolves to the intended module, for example:
  `python -m pipelines.$FEATURE.$PIPELINE_MODULE`.
- Keep staging and production jobs explicit and separately tagged; do not use a
  runtime branch check to choose production accidentally.
- Do not execute staging or production jobs during review unless the user has
  explicitly confirmed readiness.

## Verification

After editing:

1. Parse the CI file as YAML using an available parser, preferably without
   changing the project environment:

   ```bash
   uv run --with pyyaml python -c 'import yaml; from pathlib import Path; yaml.safe_load(Path(".gitlab-ci.yml").read_text()); print("valid YAML")'
   ```

2. Run `git diff --check`.
4. Review the diff and verify the effective concrete job, not only its anchor. In GitLab YAML, a child job's `variables:` mapping can replace the inherited mapping rather than deep-merge it. Re-state critical inherited variables such as `DOCKER_HOST`, `DOCKER_TLS_CERTDIR`, and `DOCKER_BUILDKIT` in concrete Docker jobs, or validate the fully expanded CI configuration. For each new job verify:
   - template inheritance is correct;
   - feature/module values match a real module path;
   - environment value and runner tag agree;
   - required service connection variables survive child-job overrides;
   - `rules` do not create an unintended automatic production execution;
   - no credentials or secret values were added.
4. If the project has a GitLab CI lint API or project CLI available, run it as an
   additional check. YAML parsing alone does not validate GitLab semantics such
   as `extends`, `rules`, runner availability, or protected variables.
5. Report CI syntax validation separately from application tests and static
   checks. A valid YAML parse is not proof that the job can run in GitLab.

## Dedicated image-build jobs

When a repository's combined Docker job builds inference and retraining targets together, add a separate manual job when the retraining image has an independent rollout or production-readiness gate. Extend the established Docker/ECR template, build only `--target retraining`, and publish both:

- the immutable commit-SHA tag for traceability;
- the stable environment tag actually consumed by configuration (for example `stg-retraining` or `latest-retraining`).

Keep staging and production jobs separate. Restrict the production job to the protected production branch and keep it manual; allow staging on the repository's established non-production branch/MR rules. Add contract tests for target selection, stable tag, immutable tag, and rules.

A dedicated image build does not execute or upsert a SageMaker pipeline. Describe it as an image build/publish job; keep pipeline upsert/start jobs separate and manual.

When the regular Docker job and a dedicated specialized-image job coexist, define the boundary explicitly: the regular template must build and publish only the default runtime target, while the specialized job owns the retraining target and its stable tags. Remove specialized target builds, pushes, alias tags, and specialized config-tag mutations from the regular template; otherwise the regular job still couples unrelated releases even if a separate job exists. Add a contract test that inspects the effective regular template and asserts the specialized target/tag is absent, while a separate test continues to assert that the dedicated job builds it.

## Run-scoped continuation for scheduled ML pipelines

When a managed retraining pipeline must retry after a downstream failure, do not rely on the original SageMaker execution ID or on a mutable `recent/` prefix. Pass a stable scheduled-window key through the pipeline parameter and CI job, for example `20260907T0000+0700__20260908T0000+0700`. The key must identify the planned data window, not the retry time.

Implement upstream steps as restore-or-execute steps: read the checkpoint for the exact key, validate every referenced artifact, restore outputs when all artifacts are valid, and otherwise execute normally. Publish the checkpoint only after all outputs pass validation and read the checkpoint back after upload. Keep the normal graph intact; do not permanently switch graph construction to `use_existing_artifacts=true` for retries.

Separate recovery meanings explicitly:

- A downstream refit/model failure: trigger the normal environment retraining job with the failed window key. Upstream data and embedding steps restore, then refitting reruns.
- A partial data-extraction failure: use the dedicated resume job/flag for extraction continuation, also with the same window key.
- A new schedule: use `auto` or a newly derived key so it cannot reuse an older window.

The CI contract must expose the key (for example `RETRAINING_RUN_KEY=auto`) and pass it to both pipeline construction/start and the Processing containers. Build the updated retraining image before triggering the managed pipeline; local tests do not prove the image contains the fix. See `references/resumable-sagemaker-run-key.md` for the validated retry sequence and the expanded-cardinality refit failure pattern.

## Explicit fresh and resume pipeline jobs

When a pipeline supports resumable data ingestion, expose separate manual jobs rather than relying on an operator to override a boolean variable in one job. Keep the existing environment job explicitly fresh (`RESUME_FROM_ARCHIVE=false`) and add a clearly named `<environment>_resume` job with `RESUME_FROM_ARCHIVE=true`. The resume job should pass the flag through the same command path, use the same environment/runners, and retain the environment's branch protection rules. Add contract tests for both values and rules. A resume flag for data retrieval must not be described as model-training checkpoint resume unless the training entrypoint restores a prior checkpoint.

## Downstream retry trigger versus extraction resume

When a retraining execution fails after upstream data and embeddings have already succeeded (for example, during refit), add a separate manual `<environment>_retry` job rather than routing the operator through the extraction-resume job. The retry job should:

- require an explicit `RETRAINING_RUN_KEY` instead of defaulting to `auto`;
- invoke the normal `start` action with the exact failed window key;
- set `RESUME_FROM_ARCHIVE=false` so the pipeline's run-key checkpoint restore path is used;
- fail early with an actionable message when the key is missing;
- preserve the environment-specific branch rules and runner tag.

This distinction matters because `--resume-from-archive=true` is for partial chunk extraction. If the archive/progress manifest already contains every expected chunk, that path may raise a misleading "nothing to resume" error before the completed-step checkpoint can be restored. A downstream retry with the same stable key and the normal start path should restore completed upstream steps and rerun the failed downstream step without re-fetching data. Keep the existing `*_resume` job for genuinely partial extraction recovery.

Add CI contract tests that assert the retry job's environment, `start` action, explicit key requirement, `RESUME_FROM_ARCHIVE=false`, manual rules, and runner tag. Validate YAML and run the focused CI tests before the full suite; report unrelated full-suite failures separately.

## Merge request lifecycle

Before creating an MR after pushing, query the provider for an existing MR with the exact source and target branches. If the existing MR is already merged, create a new MR for the new commit; do not report the merged MR as carrying post-merge changes. After creating or updating an MR, read it back and verify IID, state, source branch, target branch, title, description, and head SHA.

When submitting Markdown descriptions through a shell API command, do not place backticks inside a double-quoted argument: the shell interprets them as command substitution and can corrupt the description. Write the description to a temporary file and pass it with the provider CLI/API's file form (for example, `--data-urlencode description@/path/to/description.md`), then read the MR back and inspect the stored description.

## Docker-in-Docker readiness and failure diagnosis

For Docker executor jobs using a `docker:dind` service, the client readiness probe runs before registry authentication or image build. Do not use a short silent timeout such as `timeout 30 ... >/dev/null 2>&1`; it collapses slow startup, a crashed service, and a non-privileged runner into the same opaque exit code (often 143). Prefer a bounded retry loop of roughly 90 seconds that logs successful readiness and, on exhaustion, runs `docker info` without suppressing its error output before exiting nonzero. A readiness timeout is not proof of a Dockerfile or registry problem: inspect runner privilege configuration and service logs after the diagnostic output is collected.

Use the DinD service hostname, not localhost: set `DOCKER_HOST=tcp://docker:2375`, set `DOCKER_TLS_CERTDIR: ""` when using the non-TLS port, and explicitly give the service `alias: docker`. Keep the client and service on the same supported version, for example `docker:27.5.1` with `docker:27.5.1-dind`; verify both image tags exist before opening an MR. A local privileged DinD reproduction becoming ready after roughly 15–20 seconds is useful evidence that a CI-only connection refusal is a readiness or runner-privilege issue rather than a bad DinD image. Standard DinD requires the GitLab runner's Docker executor to have `privileged = true`; this cannot generally be repaired from the project YAML alone.

Use `echo "$CI_JOB_TOKEN" | docker login --password-stdin ...` rather than CLI password arguments. If the diagnostic shows `unix:///var/run/docker.sock` despite a DinD template, inspect effective child-job variables first; the inherited `DOCKER_HOST` was likely replaced.

When a user or platform policy requires a minimal MR, do not add a new verification stage or publishing exception merely to test a build. Preserve the existing stage graph and deployment rules unless explicitly authorized; make the smallest builder/readiness change and validate it statically before requesting review.

After pushing a fix, identify the exact commit used by the failing pipeline (`CI_COMMIT_SHA`/checked-out SHA). A merge pipeline can legitimately run an earlier merge commit and exclude a later branch push; do not claim the fix was tested until a new pipeline runs the fixed head. Re-query the MR after pushing because automatic merge can close or merge an MR between checks; create a follow-up MR for commits pushed after the merge.

See `references/dind-readiness-and-mr-workflow.md` for the tested readiness pattern, effective-variable check, and safe MR-description submission workflow.

## Production-readiness gate

A successful local test suite, valid CI YAML, and a correct artifact graph prove only offline/static behavior. Do not call a retraining image or SageMaker pipeline production-ready until the environment's image tag exists in ECR and an explicitly authorized STG execution verifies checkpoint creation, ONNX export, manifest lineage, consumer loading, and downstream outputs. Keep the PRD job manual and do not trigger AWS during review unless the user explicitly confirms readiness.

A successful GitLab scheduler job proves only that the pipeline was published or started. For a SageMaker job, capture the returned execution ARN from the job trace and perform an independent `describe-pipeline-execution` read-back until the terminal status is known. Report `CI job succeeded`, `pipeline started`, and `SageMaker execution succeeded` as separate claims. If the AWS token expires during read-back, report the verification as blocked and never upgrade the CI result into an execution-success claim; reauthenticate and re-check before declaring STG success.

## Direct CLI triggering of an existing SageMaker pipeline

When an operator asks how to run the already-registered pipeline from a SageMaker terminal, provide the direct AWS CLI path separately from the repository's definition-deployment path:

```bash
export AWS_DEFAULT_REGION=ap-southeast-1
aws sagemaker start-pipeline-execution \\
  --pipeline-name <registered-pipeline-name> \\
  --region ap-southeast-1 \\
  --query PipelineExecutionArn \\
  --output text
```

Capture the returned execution ARN and read it back with `describe-pipeline-execution`; poll until `Succeeded`, `Failed`, or `Stopped`. Starting an existing definition does not deploy new source code or update the SageMaker graph.

If the desired code is not yet represented in SageMaker, use the repository's explicit upsert/start entry point instead. Inspect it first: some modules call both `pipeline.upsert(...)` and `pipeline.start()` at import time, so invoking the module can create a new execution as a side effect. Do not tell an operator that a CLI start used the latest branch unless the definition was upserted from that branch first.

Treat environment labels as configuration contracts, not assumptions. A project may use a non-obvious mapping such as `ENV=dev` for an STG pipeline whose registered name is `seller-segmentation-stg`. Confirm the loader's environment selector, configured pipeline name, and AWS region before giving the command. When the code uses `ENV=dev` for STG, explicitly warn operators not to substitute `ENV=stg`.

For an upsert/start module, report three distinct outcomes:

1. definition upserted;
2. execution ARN returned;
3. execution reached a terminal status.

Do not collapse them into "the pipeline succeeded." AWS authentication must be valid for both the start and read-back calls; an expired token blocks verification rather than proving failure or success.

## Pitfalls

- Calling a job a "trigger" when it only runs a local module: describe the
  actual behavior (upsert/start/invoke) accurately.
- Copying a job without checking the template: duplicated credentials,
  dependency setup, or AWS role assumptions can drift from the CI contract.
- Adding a production fallback rule such as `- when: manual` without checking
  existing policy: this may expose production execution from arbitrary branches.
- Using `ENV=prod` when the configuration expects `ENV=prd` (or vice versa).
- Validating only YAML and claiming GitLab CI success: parser validation cannot
  detect missing runners, protected-variable restrictions, invalid includes, or
  module import failures.
- Running a cloud pipeline merely to test the CI job: validate statically first
  and request explicit readiness before any real execution.
- Assuming a locally chosen branch name is accepted by the GitLab server: check
  the repository's branch-name policy before pushing. A pre-receive hook may
  require an uppercase ticket prefix such as `HOTFIX-123/...`; if a push is
  rejected for naming, rename the local branch, push the compliant name, and
  verify the upstream tracking branch rather than retrying the invalid refspec.

## Support reference

See `references/sagemaker-trigger-pattern.md` for the reusable environment,
runner, and rule pattern used for SageMaker-style pipeline invocations.
