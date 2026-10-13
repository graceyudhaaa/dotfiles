# Reusable package scope

Use this reference when a shared utility has received a feature request from one consuming project and the feature may be domain-specific.

## Scope test

Ask whether the proposed type or method describes:

- a transport/infrastructure concern reusable across consumers; or
- a business contract belonging to one consuming project.

Examples of domain leakage include user-segmentation mutation DTOs, order-specific batch envelopes, or convenience methods whose payload shape is tied to one event contract. Keep these in the consumer. The shared client should expose a generic JSON-compatible payload path and reusable transport behavior such as authentication, headers, retries, and response handling.

## Safe correction recipe

1. Inspect the checkout state and existing diff. Do not reset a dirty worktree or rewrite unrelated changes.
2. Locate every definition, import, public export, convenience method, and test for the domain-specific addition.
3. Add a focused regression test before changing production code. A useful assertion is that the shared module and its public package namespace do not define/export the domain types; retain a test for the generic payload path.
4. Run the new test and observe the expected failure.
5. Remove the domain-specific definitions and convenience methods, then remove their imports/exports/tests. Preserve unrelated behavior changes in the same files.
6. Run the focused suite, compile/import checks, and `git diff --check`.
7. Run the wider suite if practical, but report collection errors and unrelated failures separately rather than expanding scope.

## Minimal regression pattern

```python
import scarlet_mlops.polaris.dto as dto


def test_shared_dto_module_does_not_define_consumer_contracts():
    assert not hasattr(dto, "ConsumerSpecificMutation")
    assert not hasattr(dto, "ConsumerSpecificBatchPayload")
```

Adapt names and the generic client assertion to the repository under review. The goal is to prevent the shared package from regaining a consumer-specific public API, not to forbid consumers from defining and using their own models.
