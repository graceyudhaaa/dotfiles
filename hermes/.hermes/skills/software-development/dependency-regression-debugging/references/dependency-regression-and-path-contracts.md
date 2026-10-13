# Dependency regressions and path-contract failures

Use this reference when a previously working cloud job fails immediately after a dependency or lockfile update.

## Proven investigation sequence

1. Capture repository status and the exact failing URI/error.
2. Compare the old and new lockfiles by package name/version. Focus first on SDK, transport, filesystem, and parser packages.
3. Search the repository for the failing path, error text, and the API object that should own the path. Confirm whether the active execution path actually reaches that code.
4. Read live provider metadata when safe and read-only. Compare the provider's canonical/resolved URI with the URI in the exception.
5. If provider metadata has one separator but the exception has two, the producer/consumer join is faulty; the provider object is not necessarily corrupt.
6. Build a minimal red-capable URI-join test or harness. The durable fix is `base.rstrip('/') + '/' + suffix.lstrip('/')` at the join boundary.
7. If the affected runtime is externally owned, do not patch an unrelated repository. A temporary dependency pin is acceptable only after verifying that the runtime installs from the repository lockfile; record the exact old/new versions and plan removal after the external fix.
8. Verify the pin or boundary fix by checking installed versions, lock consistency, focused tests, compile checks, and diff whitespace. Do not claim the cloud job succeeded without an authorized rerun and observed execution result.

## Case pattern

A Feature Store base URI such as `s3://bucket/prefix/` can be valid provider metadata. A naive join with a generated suffix creates `s3://bucket/prefix//account/...`. Older clients may tolerate this; newer clients may reject it during validation. This is a compatibility signal, not proof that the provider changed the stored URI.
