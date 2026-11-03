# Orca external security gate + remote-rebase reconciliation (GitLab MR)

Session-proven recipe from the ml-pricing uv migration (DWH-6088, MR !264). Complements
`gitlab-mr-security-remediation.md` with scanner-identity and git-reconciliation lessons.

## External scanner gate (Orca)

- A pipeline can be marked **failed** by an external security gate even when the only
  visible job (semgrep) succeeds. Do not chase visible jobs — the real findings are in
  the scanner's discussion comments.
- The **Orca Security Scan Summary** comment (author `devopsADMO`, non-resolvable) is
  replaced on every scan and contains a table: IaC / SAST / Secrets / **Vulnerabilities**
  with a per-row package → CVE ID → installed version → fixed version, plus a
  `#orca-skip-pipeline` escape hatch comment (never use it to bypass; fix the findings).
- The per-finding threads (resolvable) auto-resolve on the next scan once fixed; the
  summary comment is the live state. Enumerate unresolved resolvable notes AND parse the
  latest summary comment body — both.
- Vulnerability findings in `uv.lock`: exact floors like `Django==5.2` resolve to the
  OLDEST release (5.2.0) → CVE flood (14 findings, all fixed in 5.2.13). Bump to the
  latest patch of the same minor, `uv lock --upgrade-package django`, re-sync, and run
  `uvx pip-audit --path .venv` for a proactive all-package signal before pushing.
- Container-lint findings (HEALTHCHECK / USER / apt-pin) arrive one package per scan —
  pin ALL apt packages at once using versions from the ACTUAL base image
  (`docker run --rm <base> bash -c 'apt-get update -qq; apt-cache policy <pkg> | awk "/Candidate:/{print \$2}"'`),
  add non-root USER, HEALTHCHECK, `apt-get clean` + lists removal, and back every policy
  with a static contract test (RED first).
- Gate state check: after the fix push, verify `blocking_discussions_resolved: true`,
  zero unresolved resolvable notes, no conflicts, and the newest pipeline green. The only
  remaining gate is the human approval (`merge_status: not_approved`).

## Merge-result SHA vs source SHA

- MR pipelines run on the **merge-result SHA** (`refs/merge-requests/:iid/...`), not the
  source branch HEAD. A pipeline SHA that differs from local HEAD is normal — reconcile
  via the MR's `sha` field and the repository's actual commits, never treat it as a
  mystery commit or someone else's push.

## Remote branch rebase (user or GitLab "rebase" button)

- If `git push` is rejected as non-fast-forward and the remote branch commits have NEW
  SHAs with the SAME messages on a NEW base (e.g. develop got a merge), the branch was
  rebased remotely. Reconcile:
  ```bash
  git fetch origin <branch>
  git reset --hard origin/<branch>      # move to the rebased version
  git cherry-pick <local-only-commit>   # re-apply any commit that never reached origin
  git push origin <branch>
  ```
- Verify after: the rebased branch still contains the intended content (grep key lines),
  and run the contract tests again on the new base.

## Handoff pattern

- User's workflow: create the MR, then **let the user review** — treat approval as the
  merge gate; do not merge or resolve the user's review threads on their behalf.
