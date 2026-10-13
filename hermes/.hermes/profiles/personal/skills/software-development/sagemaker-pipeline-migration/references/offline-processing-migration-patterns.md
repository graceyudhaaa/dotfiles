# Offline SageMaker Processing Migration Patterns

Reusable notes from a sparse-repository Play Store review migration. Apply the patterns to other extraction -> batch-inference pipelines; do not copy task-specific names or identifiers.

## Donor and target boundary

When the target branch is a placeholder and the implementation lives on a donor ref, import an explicit allowlist first and commit that baseline separately. Keep the approved migration plan untracked if it is workspace metadata. Verify the feature branch and protected base branch independently before delegated edits.

## Stable processing handoff

Use a canonical review-text column at the extraction boundary (`content` in this migration) and pass it explicitly to the classifier. Test the real extraction artifact through the classifier default, not only synthetic classifier-only schemas. A stable filename such as `extracted_reviews.csv` plus a deterministic output schema makes recursive SageMaker mount discovery testable.

For classification, reject ambiguous input discovery, absolute or `..`-containing input/output names, malformed model JSON, non-list results, non-object entries, and result cardinality different from the input batch. For zero-row input, write a stable empty schema and do not construct or call the model client.

## Import and runtime boundaries

A service entrypoint that also exposes pipeline operations must avoid constructing a Nova/Bedrock processor at module import. Use lazy runtime construction or dependency injection. Keep extraction database readers, secret helpers, SageMaker constructors, pipeline upsert, and pipeline start behind runtime functions. The safe definition action builds/serializes only; mutation is available only through explicitly selected actions.

## Testable SageMaker definition

Build the pipeline through a pure `build_pipeline(...)` seam with injected session, ProcessorBuilder, ProcessingStep, input/output, network, and secret helpers. Assert extraction -> classification order, explicit dependency, mounted config path, output handoff, image/role/network settings, and tags. A delegated claim is insufficient: re-read changed files, inspect commit/status, and reproduce focused plus full offline checks in the parent context.

## Container and CI contract

If processing scripts are outside the application package, assert the Docker image includes `pipelines/` or otherwise prove the SageMaker `code=` path supplies them. Install test tooling in the declared development dependency group and lockfile if CI runs tests. For private package indexes, use BuildKit secret mounts during dependency installation; do not pass credentials through Docker `ARG`, `ENV`, or CI build arguments. CI image registry/repository, environment suffixes, settings image tags, and pipeline image URI construction must be checked by static tests without contacting ECR.

## Verification evidence

Separate canonical suite output, focused tests, and ad-hoc contract probes. After an edit, a fresh probe should use an OS-managed temporary file/directory with a unique prefix, run against the project virtualenv, capture stdout and exit status, and clean up in `finally`. If a broad probe fails because of an unrelated pre-existing behavior, narrow it to the changed contract and report the unrelated finding rather than silently expanding scope.
