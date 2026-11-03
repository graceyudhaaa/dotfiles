# Fresh verification evidence

Use this reference when a user asks for fresh, ad-hoc, or independent verification after an earlier test report.

1. Treat the request as a new evidence requirement. Earlier pytest output, a delegated agent's report, or a previous commit summary is historical context, not proof of the new probe.
2. Run the probe against the current checkout and capture exact stdout plus exit status. Label the result separately from focused tests, compile checks, and the full suite.
3. Exercise the external contract with real fakes and an OS-managed temporary directory, for example:

   ```python
   with tempfile.TemporaryDirectory(prefix="hermes-verify-") as directory:
       result = run_task(fake_dependency, Path(directory))
   ```

4. Verify observable behavior: output paths/files, schemas, labels, dependency-call counts, and explicit empty/error behavior. Do not merely repeat internal assertions.
5. If cleanup is blocked by the environment, report the exact artifact path and blocker. Do not claim removal, and do not overstate a passed probe as failed solely because cleanup was blocked.
