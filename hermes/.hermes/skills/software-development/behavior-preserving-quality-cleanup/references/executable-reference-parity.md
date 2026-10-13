# Executable Reference Parity

Use this checklist when production code is intended to mirror a notebook or experiment.

## Comparison

- Extract executable cells, not only prose.
- Compare transformations, including log/scale operations and zero or missing-value handling.
- Compare quantile ranges and estimator-specific defaults.
- Compare category lists and all fitted attributes needed by serialization.
- Compare output filenames exactly.

## End-to-end contract

Trace the producer CLI, ProcessingInput and ProcessingOutput paths, manifest keys, and every downstream consumer. A correct local artifact with an incompatible filename is still a contract failure. If SageMaker ProcessingOutput publishes a local directory, do not also manually upload the same files to the same prefix unless that duplication is explicit and tested.

## Implementation and tests

Prefer the project's actual transformer classes when they encode behavior such as log-plus-robust scaling. Do not substitute a generic scaler merely because its fitted attributes look similar.

Tests must exercise the production entrypoint or JSON update path. Helper-only tests are insufficient when the entrypoint bypasses the helper. Include NaN/missing nested-feature cases when the reference explicitly guards list-shaped values.

## Verification reporting

Run focused tests first, then the canonical suite. Report them separately and distinguish pre-existing failures from regressions introduced by the change.

Common misses: raw versus logged price fitting; 15th/95th versus 25th/75th quantiles; stale categorical encoder state; `default_*` filenames not consumed downstream; and NaN values treated as iterable lists.
