# Push-response MR verification

When GitLab's SSH push response prints a concrete merge-request URL and IID (for example, `View merge request for <branch>: https://gitlab.example/.../-/merge_requests/72`), treat that as evidence that the server created or resolved an actual MR, unlike a generic `/-/merge_requests/new` URL.

Still verify independently:

1. Read back the source ref with `git ls-remote --heads origin <branch>` and compare its SHA to the committed `HEAD`.
2. Attempt an authenticated GitLab API/CLI read of the returned IID to verify `source_branch`, `target_branch`, title, and state.
3. If API authentication is unavailable or rejected, report the concrete URL/IID as server-reported and the branch SHA as verified, but label target/state/merge status as unverified. Do not claim the MR is merged or that its target is correct.
4. Record the limitation; do not fabricate API output or silently downgrade a concrete server response to a generic prefilled-link claim.

Keep the distinction explicit:

- branch pushed: remote ref and SHA verified;
- MR identified: concrete URL/IID returned by GitLab;
- MR metadata verified: API/CLI read-back succeeded;
- merged: target ref or MR merged state verified.
