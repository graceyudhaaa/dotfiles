# Derived feature width and vocabulary drift

Use this checklist when a retraining pipeline emits different user/ad ONNX input widths across environments.

## Evidence to collect

- Exact S3 URI for each ONNX model.
- Exact transformer JSON/pickle URIs and training manifest URI from the same run.
- ONNX Runtime input/output shapes for user and ad towers.
- Fitted encoder `categories_`, configured categories, `handle_unknown`, and input-column order.
- Per-converter output widths and final concatenation order.
- Environment, data-window, and sample/max-row settings.

## Differential diagnosis

A small staging sample can fit only categories observed in that sample, changing the width if encoder categories are inferred. Reproduce the observed shape by summing fixed blocks, embedding widths/repetition limits, and fitted vocabulary cardinalities. If the arithmetic matches, the issue is vocabulary pinning, not ONNX serialization.

Also compare the model and neighboring transformer files by run identity. A correct ONNX shape next to transformer JSONs from another refit is an artifact-provenance failure and must not be deployed as a set.

## Safe migration pattern

- Define one ordered canonical vocabulary in source control.
- Define the old production vocabulary separately; do not overwrite it.
- Select `canonical` or `legacy` explicitly in environment config.
- Keep production on `legacy` until all online feature builders and consumers accept canonical features.
- Use unknown-category handling that preserves fixed width.
- Assert expected user and ad dimensions before publishing.
- Test both modes and document the exact ordered lists and migration state.

## Reporting discipline

Separate verified facts from hypotheses. State exact dimensions and the command/tool used to inspect them. If a category list's prose count conflicts with its comma-separated values, report the discrepancy and ask for the intended grouping; do not normalize the value silently.
