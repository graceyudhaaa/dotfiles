# Runtime and build-provenance incident notes

Use this reference when documenting failures in containers, SageMaker jobs, CI/CD, or other multi-stage runtime paths.

## Evidence pattern

- Preserve the exact user-reported log boundary: successful outputs, final error, exit code, command, branch/ref, and date.
- Keep source-control evidence separate from deployed-artifact evidence. A branch name or mutable image tag does not prove the source revision packaged into the executed image.
- Record the fix revision, executed revision (if known), image URI/digest, pipeline/job revision, and runtime command. Mark unavailable identities as evidence gaps.
- Trace source commit → image build → registry artifact → pipeline/job definition → runtime command.

## Post-workload native crashes

If the workload completes and writes its outputs before SIGSEGV/exit 139, investigate native teardown, worker shutdown, filesystem/client finalization, and destruction ordering before blaming the workload or serialization. A focused regression test should assert cleanup ordering. The remote fix remains unverified until the packaged file/image is inspected and a rerun exits 0 with artifacts read back.

## Documentation wording

Separate three claims:

1. User-reported runtime evidence.
2. Repository evidence showing where the fix exists or is absent.
3. Independently executed tests or remote verification.

If the current branch later contains the fix, state that separately; current ancestry does not prove an older image was rebuilt from it. Keep rebuild, rerun, and artifact verification explicitly planned until tool evidence exists.
