---
name: ml-training-image-provenance
description: "Debug ML training failures at the image provenance boundary."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [mlops, sagemaker, containers, image-provenance, native-crash, teardown, ci-cd]
    related_skills: [systematic-debugging, test-driven-development, training-runtime-estimation]
---

# ML Training Image Provenance and Native Teardown Debugging

## When to use

Use this skill when a SageMaker, Kubernetes, batch, or other ML training job:

- completes epochs or writes model artifacts but exits non-zero afterward;
- reports SIGSEGV, exit code 139, abort, bus error, or a native-library crash;
- appears to run a fix that is present in source but the failure recurs;
- uses a mutable container tag, branch-based build, cached image, or separately built training target.

This skill complements systematic debugging: it specializes the CI → registry → pipeline → container → process-lifecycle boundaries common to ML training.

## Core principles

1. Separate application progress from process exit status. A checkpoint on disk is not proof that the training job succeeded.
2. Treat branch names and mutable tags as labels, not provenance. The executable image digest and source revision packaged into it are the evidence.
3. For native crashes, inspect resource ownership and destruction order. A cleanup call that exists in source may still be ineffective, unreachable, or ordered incorrectly.
4. Prefer behavioral lifecycle tests over source-string assertions. A test that only searches for `shutdown()` can pass when the object has no such method.
5. Never claim a staging rerun is safe until the image and pipeline reference have both been verified.

## Investigation workflow

### 1. Classify the failure boundary

Read the complete job tail and record:

- last successful application message;
- artifact paths and write completion messages;
- exact command, interpreter, exit code, signal, image URI/tag/digest, and job timestamp;
- whether failure occurred in the training loop, serialization, upload, or interpreter teardown.

If model files were written before SIGSEGV/139, rank native teardown above convergence and checkpoint serialization. Do not infer that an artifact is valid merely because it exists.

### 2. Trace build and deployment provenance

For every boundary, record the immutable identity:

```text
source commit → CI pipeline/job → Docker target → registry digest → pipeline definition → training job
```

Check all of the following:

- the source commit that triggered the build;
- whether the Dockerfile has separate inference/retraining targets;
- which target the CI job built;
- the pushed tag and digest;
- which tag or digest the SageMaker estimator/processor uses;
- when the pipeline was upserted relative to the image build;
- whether registry or Docker layer caching could have reused an older source layer.

If source contains a fix but the job behavior contradicts it, inspect the packaged file inside the image. The likely fault is stale image delivery until disproven. Mutable tags such as `stg-retraining`, `latest`, or `develop` should be treated as unsafe for diagnosis; use an immutable version or digest and log it at job start.

### 3. Audit native resource lifecycle

Map every native-backed object created by the data path: PyArrow filesystems/datasets, CUDA contexts, multiprocessing workers, memory maps, database clients, and temporary native buffers. For each object, identify:

- who creates it;
- whether it is held by a generator, iterator, wrapper, or trainer;
- how it is explicitly closed or shut down;
- whether references are dropped before global/native finalization;
- whether cleanup executes on both success and failure paths.

Be suspicious of public-looking cleanup calls. Verify the runtime API directly, for example with `hasattr`, `inspect`, a minimal REPL probe, or the installed library documentation. In PyTorch, worker shutdown is associated with the iterator (`_shutdown_workers()`), not a public `DataLoader.shutdown()` method. Wrappers such as a limiting/replay loader must be unwrapped before cleanup.

For PyArrow S3 access, cleanup should stop active loader iterators, remove dataset/loader/trainer references, run garbage collection, and only then invoke `pyarrow.fs.finalize_s3()`. Keep finalization guarded if CPU-only execution can legitimately skip S3 initialization, but do not silently hide the primary failure before logging it in production code.

### 4. Build a tight behavioral regression test

Start RED with a test at the lifecycle seam. It should verify behavior, not source text:

- create a real or faithful test double with an iterator exposing `_shutdown_workers()`;
- invoke the production cleanup helper;
- assert the iterator shutdown method was called;
- assert the wrapper was unwrapped;
- assert references are cleared when that is part of the safety contract;
- assert finalization occurs after worker/resource cleanup.

Also test zero-worker and CPU-only paths. If a native crash cannot be reproduced locally, use a deterministic lifecycle contract test plus a container smoke test that runs the packaged entry point through artifact write and clean exit.

### 5. Implement minimally and verify in layers

Use this sequence:

1. Write the failing behavioral test and run it to confirm RED.
2. Implement the smallest lifecycle correction.
3. Run the focused regression tests.
4. Run lint, type checks, compile checks, and relevant pipeline tests separately.
5. Build the exact Docker target locally or in CI.
6. Inspect the resulting image's source file and metadata.
7. Push an immutable tag/digest and update/upsert the pipeline.
8. Run staging only after the image identity is recorded.
9. Confirm exit code 0 and read back the expected model artifact.

Do not combine a code fix, image rebuild, pipeline change, and data/config change without recording each identity; otherwise a successful rerun cannot prove which change fixed the issue.

## Common false positives

- A regression test searches for `finalize_s3()` but never calls the cleanup path.
- A test searches for `loader.shutdown()` even though the runtime class has no such method.
- The source branch is correct but the retraining Docker target was not rebuilt.
- The image tag is correct but the pipeline was upserted before the tag moved.
- A checkpoint exists, so the job is reported as successful despite exit code 139.
- Cleanup is wrapped in `except Exception: pass`, masking an ineffective or failing teardown operation.

## Required final report

Report explicitly:

- confirmed failure boundary;
- source commit and image digest used by the failing run, if known;
- root cause versus contributing factors;
- changed files and tests;
- focused and canonical verification results separately;
- whether an image was built/pushed and whether SageMaker was rerun;
- exact remaining operator action.

Never report “fixed in production” when only source and local tests changed.

## Reference

See `references/sagemaker-native-teardown-case.md` for the condensed PyTorch/PyArrow teardown case and verification checklist from a real retraining incident.
