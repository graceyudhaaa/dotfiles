# SageMaker Pipeline upsert role contract

## Symptom

A pipeline script reaches `Pipeline.upsert()` and fails with:

```text
ValueError: An AWS IAM role is required to create or update a Pipeline.
```

This can happen even when the resolved role was already passed to a processor/processor builder.

## Root cause

The SageMaker SDK treats the processor role and pipeline deployment role as separate call paths. In SDK v2, `Pipeline.upsert()` accepts an explicit `role_arn` argument and validates it before creating or updating the pipeline. Passing `role_arn` only while constructing a processor does not satisfy this validation.

## Safe implementation pattern

1. Resolve the role through configuration or an injected secret helper while building the definition.
2. Keep definition construction side-effect-free.
3. Retain the resolved role as deployment metadata on the returned definition or in an explicit deployment context.
4. Pass it only at the explicit mutating boundary:

```python
pipeline.upsert(role_arn=resolved_role_arn, tags=pipeline_tags)
```

5. Keep `definition`, import, and `start` behavior separate; `start()` does not replace the role requirement for `upsert()`.

## Offline regression check

Use a fake pipeline whose `upsert(**kwargs)` records its arguments. Assert that the explicit upsert action forwards the role and tags, and that no start call occurs. Also test the pure definition path and module import with fakes so the fix does not introduce deployment side effects.

Do not use a real AWS role, account identifier, secret value, or live SageMaker call for this check. Verify the installed SDK signature locally when versions differ:

```python
import inspect
from sagemaker.workflow.pipeline import Pipeline
print(inspect.signature(Pipeline.upsert))
```
