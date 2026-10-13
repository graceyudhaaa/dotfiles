# Retraining Docstring Contracts

Use this contract when adding or modifying SageMaker retraining code.

## Functions and methods

Every new or modified function/method has a complete docstring with:

- `Args`: every parameter, including keyword-only parameters and optional defaults;
- `Returns`: the returned value and its shape/meaning, when the function returns a value;
- `Raises`: expected validation or runtime exceptions when callers need to handle them;
- side effects when the function writes files, uploads artifacts, mutates AWS state, or invokes an external service.

For `None`-returning task entrypoints, explain the observable side effect and state that the function returns no value when useful. For pipeline action functions, explicitly distinguish pure definition construction from AWS-mutating actions.

## Classes

Every new or modified class has a docstring describing its purpose and externally relevant lifecycle. Dataclasses should document their fields under `Attributes`, especially fields that form artifact, manifest, or configuration contracts. Client wrappers should document their injected or created client attributes and the external service they call.

## Retraining-specific examples

- A data-window validator documents environment, total days, chunk size, expected count, and `ValueError` conditions.
- A SQL builder documents the date boundaries, lookback semantics, and returned SQL string.
- A Processing task documents mounted inputs, output trees, timezone/date behavior, external readers, and output summary.
- A pipeline step factory documents configuration/secret dependencies and which output is consumed downstream versus retained for archive.
- A final handoff publisher documents all four source inputs, the optional uploader callback, the returned filename map, and the five-file invariant.

## Verification

Run an AST-based audit over the retraining package and task entrypoints to identify functions, methods, and classes without docstrings. Then run focused tests, Ruff, compilation, and `git diff --check`. The audit is a completeness check; it does not replace review of whether parameter and return descriptions are accurate.
