# Domain Contract Ownership at Shared-Client Boundaries

## Use case

A shared utility library is meant to support several projects, but a recent integration added DTOs or convenience methods that only make sense for one domain (for example, seller user segmentation). The fix is to move domain models to the project-specific producer/consumer edge and keep the shared transport API generic.

## Boundary rule

- The domain project owns domain DTOs, field aliases, validation constraints, and envelope construction.
- The shared library owns transport configuration, authentication, retries, serialization primitives, and a generic publish/send method.
- Do not add a domain-named client method such as `publish_batch()` to a reusable client when callers can use `publish(topic, payload, partition_id=...)`.
- A project-specific job may validate with local Pydantic models, then call the generic client with `model_dump(mode="json")` so the shared library does not import or export the domain schema.
- If the project imports a transitive package directly (for example, Pydantic), declare it directly and refresh the lockfile.

## Migration recipe

1. Search all repositories and tests for the domain DTO and specialized client method before removing them from the shared library.
2. Add the models to the domain job/module, preserving field names, aliases, defaults, and constraints.
3. Replace the specialized shared-client call with the generic transport method and a JSON-compatible dictionary payload.
4. Keep shared-library imports lazy in standalone jobs; load the transport client only inside the publish function.
5. Add a focused regression test proving model ownership and another proving the generic method receives the expected topic, payload, and partition key.
6. Run the domain project's locked dependency resolver, focused tests, lint, type checking, and compile/import checks separately.
7. Verify the locked shared-library version actually exposes the generic method. Do not infer compatibility from a local checkout alone.

## Offline verification pattern

Use fake transport modules or a fake client so no network call occurs. A minimal check should assert:

- the domain payload validates and serializes to the expected JSON shape;
- one batch produces one generic publish call;
- the per-user partition identifier is preserved;
- the removed specialized method is not called;
- the source has no stale import from the shared library's domain DTO module.

For a direct `importlib.util.spec_from_file_location()` load of a module using `from __future__ import annotations` and Pydantic models, register the module in `sys.modules` before `exec_module()`; otherwise Pydantic may fail to resolve forward references even though the real import path works.

Use precise stale-reference assertions: `"client.publish_batch" not in source`, not a broad substring check that also matches a valid function named `publish_batches`.

Label a temporary probe as **ad-hoc verification**, include its exact command and PASS marker, and do not call it a green suite.

## Review checklist

- [ ] Shared utility has no domain-specific DTO or client method.
- [ ] Domain project owns schema validation and payload construction.
- [ ] Generic client receives a JSON-compatible mapping.
- [ ] Direct dependencies are declared and lockfile is updated.
- [ ] Focused tests cover both schema ownership and transport interaction.
- [ ] Locked-package API compatibility was checked.
- [ ] Offline verification is clearly separated from canonical test results.
