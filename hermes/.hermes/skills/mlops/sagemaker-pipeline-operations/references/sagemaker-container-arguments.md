# SageMaker ContainerArguments contract

SageMaker validates processing-job arguments before launch. A list containing `None` or `""` fails with an error such as:

```text
Found null or empty string in ContainerArguments at index N.
ContainerArguments and ContainerEntrypoint may not contain null or empty strings.
```

Safe pattern:

```python
arguments = ["--required", required_value]
if optional_value:
    arguments.extend(["--optional", optional_value])
```

The optional flag and value must be omitted together when unset. Do not pass an empty value and do not retain a flag without its value.

Verification:

1. Render the argument list offline for default and configured cases.
2. Assert every argument is non-empty and the optional pair is absent/present as expected.
3. Run focused tests, compile/static checks, and `git diff --check`.
4. Re-upsert the SageMaker Pipeline definition.
5. Read back the published definition before starting a new execution.
6. Inspect the execution ARN and status independently after starting.
