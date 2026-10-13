# Standalone from-scratch retraining checklist

## Required notebook sections

1. Scope markdown: exact raw inputs, prohibited reuse, local-only output, and disabled-by-default safety.
2. Bootstrap: root resolution, deterministic seed, flags, output directory, exact partition lists.
3. Read-only materialization: strict URI parsing, local paths, missing-input failure, no upload helper.
4. Derived data: bounded chunk iteration, deterministic ad-text construction, provenance counts/hashes.
5. Fresh embeddings: opt-in client, retry boundary, blank-text policy, shape/order/finite-value checks.
6. Fresh transformers: training-only fit, explicit unknown handling, portable JSON, round-trip check.
7. Local loaders: train/validation/test isolation, bounded smoke iteration, non-empty assertions.
8. Fresh model/trainer: explicit architecture, training-only gradients, validation/test metrics, portable checkpoint.
9. ONNX export: dynamic batch axes, actual feature widths, ONNX Runtime load/shape check.
10. Handoff: exact five-file membership and portable manifest with source/split/model provenance.

## Static contract test

Assert all literal raw URIs, explicit split expressions, stage function names, final handoff names, disabled defaults, and a denylist covering existing retraining modules, notebooks, artifact resolvers, upload APIs, SageMaker mutation, and prior serialized artifacts.

## Evidence matrix

| Layer | Proves | Does not prove |
|---|---|---|
| JSON/AST | Notebook structure and syntax | Runtime imports or data access |
| Static contract tests | Scope and no-reuse boundary | Model quality |
| Disabled dry execution | Definitions are import-safe and flags are respected | S3/Bedrock/training |
| Local fixtures | Transformer/loader/model/export control flow | Real schema or AWS permissions |
| Real data + Bedrock run | Actual derived data, training, and local handoff | Deployment or endpoint behavior |
| ONNX Runtime check | Local model file loads and shapes agree | SageMaker image compatibility |
| Live inference | Endpoint behavior | Training provenance unless manifest is checked |

## Completion report

Report exact commands and exit codes, actual chunk row counts, fresh embedding count and dimension, fitted feature widths, train/validation/test metrics, ONNX Runtime result, and absolute artifact path. Label every skipped layer explicitly. Never call a static or disabled run a completed model training run.
