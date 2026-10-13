# Environment-specific SageMaker pipeline schedules

Use this pattern when only production should run on a recurring schedule and staging must remain unscheduled.

## SDK boundary

In SageMaker Python SDK v2, the relevant APIs are:

```python
from sagemaker.workflow.triggers import PipelineSchedule

pipeline.upsert(role_arn=resolved_role_arn, tags=pipeline_tags)
pipeline.put_triggers(
    triggers=[
        PipelineSchedule(
            name=f"{pipeline.name}-daily",
            rate=(1, "day"),
        )
    ],
    role_arn=resolved_role_arn,
)
```

`put_triggers` must run after `upsert`: the SDK describes triggers for an existing pipeline and raises if the pipeline does not exist. `PipelineSchedule(rate=(1, "day"))` resolves to the EventBridge expression `rate(1 day)`.

## Safe dispatch pattern

- Keep `build_pipeline(...)` pure. Do not call `upsert`, `put_triggers`, or `start` while constructing a definition.
- Store the resolved environment and IAM role as non-service metadata on the returned definition, or pass them in an explicit deployment context.
- In the `upsert` action, upsert first, then call `put_triggers` only when the resolved environment is exactly `prd`.
- Do not call `put_triggers` for `stg`; `definition` and `start` should not create schedules.
- Let schedule errors propagate rather than reporting deployment success when the trigger was not created.

## Offline contract tests

Use a fake pipeline with `upsert` and `put_triggers` call records. Assert all of the following without AWS:

1. PRD upsert calls `put_triggers` exactly once.
2. The trigger contains one `PipelineSchedule` with the expected name and daily rate.
3. The resolved IAM role is forwarded to both `upsert` and `put_triggers`.
4. STG upsert does not call `put_triggers`.
5. Definition and start actions do not configure schedules.

This proves environment branching and action ordering while avoiding EventBridge/SageMaker mutations.
