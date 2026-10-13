---
name: standalone-ml-retraining-notebooks
description: "Use for standalone from-scratch retraining notebooks."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [mlops, retraining, notebooks, sagemaker, pytorch, onnx, testing]
    related_skills: [software-development/test-driven-development, software-development/sagemaker-pipeline-migration]
---

# Standalone ML Retraining Notebooks

Create a reproducible manual model-artifact harness from explicitly named raw inputs. The notebook is an independent experiment, not a thin wrapper around the production retraining pipeline, an existing retraining notebook, or previously serialized model artifacts.

## Trigger

Use when a user asks for a test model artifact, a local retraining notebook, or a from-scratch retraining flow over a fixed data window, especially when they explicitly prohibit reuse of existing retraining code or artifacts.

## Core contract

- Start from only the raw inputs explicitly named by the user. Treat manifests, transformers, embeddings, checkpoints, model archives, and prior notebooks as prohibited inputs unless the user explicitly permits them.
- Define fresh local stages for data materialization, derived training inputs, embedding generation, transformer fitting, dataset transformation, model training, checkpointing, and export.
- Reuse third-party libraries where appropriate, but do not import the repository's retraining task functions, trainer, dataset helpers, transformer implementations, artifact resolvers, or ONNX exporter when the request says from scratch.
- Keep external operations opt-in and visibly disabled by default: S3 downloads, Bedrock calls, training, ONNX export, uploads, SageMaker actions, registration, and deployment.
- Separate evidence layers: static notebook validation, disabled dry execution, local fixture execution, real data materialization, training/export execution, and live inference are distinct claims.

## Workflow

1. Write a static notebook contract test first and observe RED. Pin exact source URIs, partition membership, required stage functions, final filenames, and a denylist for prohibited repository reuse and external-write APIs.
2. Bootstrap the notebook without cloud calls. Resolve the repository root robustly from either the repository directory or `experiments/`, set safe flags, set deterministic seeds, and assert the requested data split explicitly.
3. Materialize only the named raw inputs. Use a strict read-only downloader that validates `s3://` URIs and writes only to a local output root. Fail with the exact missing local path when downloads are disabled; never fall back to another environment or artifact prefix.
4. Derive the ad/text or auxiliary inputs from the raw chunks one chunk at a time. Bound memory, deduplicate deterministically, record row counts and provenance, and avoid retaining all raw DataFrames.
5. Generate fresh embeddings or other expensive derived artifacts behind an explicit flag. Validate uniqueness, row count, finite values, dimensionality, ordering, and missing-ID coverage before using them.
6. Fit fresh transformers on training partitions only. Persist feature order, vocabularies, numeric statistics, unknown handling, output widths, schema version, and source provenance in a portable JSON contract. Transform validation/test partitions without updating fitted state.
7. Stream transformed chunks through a local dataset abstraction. Keep separate train, validation, and test loaders and assert each has data before training. Use bounded smoke limits and zero workers by default.
8. Define the model and trainer locally when repository reuse is prohibited. Preserve the requested architecture and loss configuration explicitly in the notebook manifest. Run validation and test evaluation without gradient updates and write a portable checkpoint only after successful training.
9. Export ONNX locally with actual feature widths, stable input/output names, dynamic batch axes, and a declared opset. Load each output through ONNX Runtime and compare output shape against a real transformed test batch.
10. Assemble an exact final handoff directory and assert membership rather than merely checking that expected files exist. For the common tower handoff, require `user_tower.onnx`, `ad_tower.onnx`, `user_transformer.json`, `ad_transformer.json`, and `training_manifest.json`.
11. Run static tests, AST validation after removing notebook magics, Ruff, type checking, and a disabled dry execution. Do not claim a real artifact until the notebook has run with real inputs and printed the verified absolute output path.

## TDD and verification

The static test must fail because the notebook is absent before the notebook is authored. After implementation, run the focused contract test, notebook JSON/AST validation, and disabled dry execution. Add local fixture tests for fresh transformer round trips, split isolation, loader exhaustiveness, model forward shapes, ONNX Runtime loading, and exact handoff membership. Keep real S3/Bedrock/training execution separate and explicitly report row counts, embedding counts, feature widths, losses, and output paths from that run.

## Safety and scope

A request for an artifact does not authorize S3 publication, SageMaker execution, model registration, or deployment. Default to a local output directory, keep upload/deployment code absent or explicitly rejected, and require a separate authorization step for external writes. Never commit generated Parquet files, embeddings, checkpoints, ONNX files, notebook outputs, credentials, or `.env` files.

## Common pitfalls

- “Reuse the production path” can violate a clarified from-scratch requirement. When in doubt, use a denylist test and define the stage locally.
- A seven-chunk 5/1/1 split is a temporal test arrangement, not evidence of statistical model quality; report the limitation.
- Fitting transformers on validation/test rows leaks information. Fit only on training chunks.
- A successful static notebook parse does not prove S3 access, Bedrock permission, training completion, ONNX validity, or inference compatibility.
- A final directory containing extra staging files is not a valid handoff; assert exact file membership.

See `references/standalone-from-scratch-retraining.md` for the detailed checklist and acceptance matrix.
