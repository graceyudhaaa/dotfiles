# Operational pipeline entrypoint

Use this recipe when a SageMaker pipeline module is being mistaken for a passive utility.

## Contract

- `build_pipeline(...)` constructs a definition and accepts injectable settings/dependencies.
- Importing the module creates no cloud session, secret lookup, pipeline upsert, or execution.
- The same module exposes `main(argv=None, pipeline_builder=None)` and an `if __name__ == "__main__"` guard.
- Supported actions are explicit: `definition`, `upsert`, and `start`.
- If direct invocation is a deployment command, choose and document its default action; a default `upsert` is acceptable only because process execution is itself explicit.
- Service/server entrypoints may provide compatibility delegates, but must not duplicate dispatch logic.

## Offline test matrix

Use a fake pipeline with counters and inject it through `pipeline_builder`:

1. `main([])` invokes only `upsert` when default action is `upsert`.
2. `main(["definition"])` invokes neither mutating method.
3. `main(["start"])` invokes only `start`.
4. A subprocess import prints only its test marker and makes no action calls.
5. `--help` exits without constructing a pipeline.

Run the focused tests before the full offline suite. Never execute the no-argument deployment command against real credentials during offline validation.

## Minimal shape

```python
def run_pipeline_action(action, *, pipeline_builder=None, pipeline=None):
    if pipeline is None:
        pipeline = (pipeline_builder or build_pipeline)()
    if action == "definition":
        return pipeline
    if action == "upsert":
        return pipeline.upsert()
    if action == "start":
        return pipeline.start()
    raise ValueError(f"Unknown pipeline action: {action}")


def main(argv=None, *, pipeline_builder=None):
    # argparse action choices; default is explicit and documented
    ...


if __name__ == "__main__":
    raise SystemExit(main())
```

The entrypoint test should assert call counts, not merely a return code; otherwise a utility-shaped implementation can appear correct while never invoking the deployment action.
