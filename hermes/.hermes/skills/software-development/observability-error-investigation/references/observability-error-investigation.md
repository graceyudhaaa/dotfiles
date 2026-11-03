# Observability error investigation checklist

## Source checks

- [ ] Exception is caught at the failing boundary.
- [ ] `logger.exception(...)` or `exc_info=True` runs inside the `except` block.
- [ ] Active request span is available at the same catch site.
- [ ] Typed and generic exception branches are covered.
- [ ] No sensitive payloads are included in logs or tags.

## Datadog span checks

```python
span = tracer.current_span()
if span is not None:
    span.set_exc_info(type(error), error, error.__traceback__)
```

Optional bounded metadata:

```python
span.set_tag("error.type", type(error).__name__)
span.set_tag("error.msg", str(error))
span.set_tag("error.stack", traceback.format_exc())
```

Prefer the supported exception API because it lets ddtrace construct the standard error fields. Keep the logging call as a separate persistence path.

## Test sequence

1. Write a fake-span regression test.
2. Run it and observe the expected failure.
3. Implement the smallest helper.
4. Run the focused test.
5. Run the full suite, compilation, and diff checks.
6. For STG, obtain explicit readiness before generating a safe failure and reading the trace/logs back.
