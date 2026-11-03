# Semantic Change Checklist

Use this after Ruff/ty or similar cleanup.

## Hunk audit

For each non-trivial diff hunk, ask:

- Did a `None` value acquire a default or change from failure to no-op?
- Did an exception class, status code, or error-wrapping path change?
- Did a fallback string, output field, row shape, or return value change?
- Did model, tool, database, filesystem, or external-call behavior change?
- Is the change required by the checker, or merely convenient hardening?

Classify the hunk as `mechanical`, `behavioral-intentional`, or
`behavioral-unintended`.

## Regression coverage

For `behavioral-intentional` hunks, add one focused test per contract:

- a normal/success path where applicable;
- the changed null, invalid-input, failure, or no-op path;
- the observable result or exception/status, not implementation details.

If a test deliberately passes an invalid value rejected by the production type
signature, cast only that fixture to `Any`; keep production annotations strict.

## Reporting

Report focused test results separately from the complete suite. Report Ruff and
type-check results separately from both. Never describe a behavioral change as
mechanical cleanup merely because all quality checks pass.
