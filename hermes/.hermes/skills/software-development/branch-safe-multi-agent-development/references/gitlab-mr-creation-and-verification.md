# GitLab MR creation and verification

Use this after local verification and an explicit feature-branch boundary.

## Workflow

1. Confirm the branch contains only intended paths:
   ```bash
   git status --short --branch
   git diff --check
   git diff --stat
   ```
2. Stage explicit paths only, inspect the index, commit, and push:
   ```bash
   git add path/to/source.py path/to/test_source.py
   git diff --cached --check
   git diff --cached --name-status
   git commit -m "<focused change>"
   git push -u origin <feature-branch>
   ```
3. Create the MR through the authenticated GitLab API when `glab` is unavailable. URL-encode the full project path and send explicit `source_branch`, `target_branch`, `title`, and `description` fields. Read the token from the configured environment; never print it.
4. Capture the returned MR IID, web URL, source/target branches, state, and commit SHA.
5. Verify the MR by reading it back from the GitLab API. If that readback times out or is blocked, do not retry destructively; the create response plus pushed branch and commit are still the evidence available, and report the verification limitation accurately.

## MR description essentials

Include the root cause, behavioral change, preserved behavior, focused/full verification commands and results, and any deployment prerequisite. Avoid claiming staging/AWS execution unless independently observed.

## Pitfalls

- Do not change the processor instance size as a workaround when the actual defect is an unbounded first-run query.
- Do not create an MR before running the focused regression test that asserts the exact SQL window.
- Do not use `git add -A`; it can include unrelated files, generated artifacts, or secrets.
- Do not claim MR verification beyond the exact API fields returned.
