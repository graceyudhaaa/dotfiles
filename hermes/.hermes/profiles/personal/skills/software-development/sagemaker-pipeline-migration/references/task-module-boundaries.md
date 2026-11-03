# Task module boundaries

## Contract

`pipelines/tasks` is the SageMaker Processing-step entry-point directory. Keep it limited to executable task scripts referenced by `ProcessingStep.code` and its package initializer. Reusable application behavior belongs in the importable application package, such as `playstore_review/`.

## Relocation checklist

1. Identify every import and usage of the task-local helper.
2. Create the equivalent module under the application package without changing behavior.
3. Update every task consumer to import from the application package.
4. Delete the old helper from `pipelines/tasks`; do not leave a forwarding shim unless backward compatibility is explicitly required.
5. Search the repository for the old module path and confirm no references remain.
6. Confirm the task directory contains only expected pipeline scripts and `__init__.py`.
7. Run task tests so the container entry-point imports exercise the relocated module.

## Verification

Use a layered check appropriate to the repository:

```text
focused task tests
full offline test suite
Ruff and type checks
compileall for the task and application packages
git diff --check
```

Also inspect the final status and diff. A successful package import alone is insufficient: the task scripts must import the relocated helper through the same path used in the Processing container, and the old task-local file must be absent.

## Common mistake

Do not treat a utility as a pipeline step merely because its code is used by a step. A module that has no SageMaker entry-point `main()` and is shared by multiple consumers belongs in the application package.
