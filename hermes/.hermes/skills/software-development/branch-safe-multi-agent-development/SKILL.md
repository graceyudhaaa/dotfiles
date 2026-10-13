---
name: branch-safe-multi-agent-development
description: "Use for delegated repository edits; protect branches."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [git, branches, multi-agent, delegation, repository, verification, tdd]
    related_skills: [project-reconnaissance, requesting-code-review, test-driven-development]
---

# Branch-Safe Multi-Agent Development

## Purpose

Coordinate delegated implementation work in a Git repository without contaminating protected branches, losing concurrent edits, or trusting unverified subagent claims. Use this for multi-task migrations, repository ports, and feature work where several agents edit or commit in a shared checkout.

## Trigger

Use when one or more subagents will write code, tests, configuration, container files, or documentation in a repository, especially when the target branch is `main`, `develop`, or another protected/staging branch.

## Workflow

### 1. Establish the branch boundary before writing

Run:

```bash
git status --short --branch
git branch --show-current
git log --oneline --decorate -n 3
git remote -v
```

Create or switch to a feature branch before dispatching any writing agent:

```bash
git switch -c feat/<short-description>
```

Verify the protected branch still points at its intended remote base. Do not dispatch writers while checked out on the protected branch.

### 2. Define isolated task scopes

Give each agent:

- the absolute repository path and current feature branch;
- the exact task boundary and files it may change;
- the test-first and verification requirements;
- an explicit instruction not to touch plans, secrets, generated artifacts, or unrelated files;
- a commit message and a request for the exact commit hash.

Prefer separate agents for independent tasks. Serialize tasks that edit the same files or depend on an evolving public contract. If the environment uses one shared checkout, assume concurrent writers can see and affect one another; keep task scopes disjoint and avoid branch switching until writers finish.

### 3. Stage explicit paths only

Never use `git add -A` in a shared or concurrent worktree. Before committing:

```bash
git status --short
git diff --check
git add path/to/allowed/file.py path/to/allowed/test_file.py
git diff --cached --name-status
git diff --cached --check
git diff --cached
```

Remove unexpected paths from the index with `git restore --staged -- <path>` while preserving their working-tree contents. Look specifically for `.hermes/` plans, `__pycache__/`, lockfile churn, credentials, and temporary verification files. After committing, verify the actual commit rather than relying on the agent report:

```bash
git show --stat --oneline <commit>
git diff-tree --no-commit-id --name-status -r <commit>
```

### 4. Verify asynchronous agent claims in the parent checkout

A completion summary is a self-report, not proof. For every completed task:

When the checkout is shared, also verify that the test run, worktree, and index describe the same files. A staged file may differ from its working-tree copy, and an untracked test can be truncated or replaced while another writer is active. Re-read the scoped files immediately before staging, inspect both `git diff` and `git diff --cached`, then run focused and full tests only after that final reconciliation. If a file changes during verification, stop, reconcile ownership, and rerun; do not report a passing result or commit from a stale run.

1. confirm the commit exists and is on the feature branch;
2. inspect its changed-file list and diff;
3. rerun the relevant focused tests in the parent environment;
4. run compilation or package-import checks;
5. inspect `git status --short --branch` for generated or unrelated files;
6. only then mark the task complete.

Distinguish canonical tests from ad-hoc scripts and report both accurately. Never claim AWS, staging, container-push, or external side effects unless independently observed with a real handle or execution result.

### 5. Review each implementation in two passes

After each delegated implementation and before starting dependent work, run two independent reviews:

- specification compliance: compare the diff and tests with the approved plan and task contract;
- code quality/security: inspect import-time side effects, error handling, path contracts, dependency use, secret leakage, and brittle tests.

Fix blocking findings, rerun focused tests, and record non-blocking follow-ups. Do not let a later task hide an unresolved defect in an earlier task.

### 6. Recover if protected-branch writes happened

If commits were accidentally made on the protected branch, first confirm no writer is still changing the checkout. Then preserve the work and restore the protected branch:

```bash
git switch -c feat/<short-description>
git stash push --include-untracked -m 'preserve feature work'
git switch <protected-branch>
git reset --hard origin/<protected-branch>
git switch feat/<short-description>
git stash pop
```

Remove generated caches, verify the feature history, and confirm the protected branch is exactly at its remote base. Treat a plan or other untracked file as valuable work: preserve it in the stash and restore it only on the feature branch.

## GitLab MR security-thread remediation

When a repository change is blocked by dependency or container-security discussions, treat the MR as a live artifact rather than only a local code task:

1. Enumerate unresolved resolvable discussions and group duplicate scanner notes by unique package/CVE/finding.
2. Trace reverse dependencies before pinning transitive security fixes. If a private parent package makes the fixed graph unsatisfiable, upgrade that parent to a compatible release and regenerate the lockfile with authenticated indexes.
3. For Docker findings, verify the actual base-image distribution and package version before pinning; add explicit non-root execution, health checks, cache suppression, and apt-list cleanup, backed by contract tests.
4. Push the fix, fetch/merge the current target branch if GitLab reports conflicts, regenerate the lockfile after the merge, and rerun focused verification.
5. Resolve discussions only after the fixed commit is pushed. Re-read the MR and discussions to verify zero unresolved resolvable threads, no conflicts, and mergeable status. Confirm the newest pipeline SHA matches the pushed commit.
6. Keep AWS/staging/manual deployment jobs separate from local verification and require explicit readiness before triggering them.

See `references/gitlab-mr-security-remediation.md` for the authenticated GitLab API, uv lockfile, scanner-remediation, conflict-reconciliation, and verification recipe.

## Pitfalls

- Starting delegated writers on `main` because the first task appears harmless.
- Trusting a subagent summary without checking the commit, diff, tests, and status.
- Using `git add -A`, which can commit plans, caches, credentials, or another agent's partial work.
- Switching branches while another writer is active in a shared checkout.
- Marking several parallel tasks complete based only on their ad-hoc verifier output while the canonical suite remains unrun.
- Calling a pipeline definition module that performs `upsert()` or `start()` during import; keep cloud actions behind explicit functions or CLI actions.
- Treating a clean import as proof that SageMaker path, image, role, network, and downstream step contracts are correct.

## Completion checklist

- [ ] Feature branch existed before the first delegated write.
- [ ] Protected branch remains at its remote base.
- [ ] Every task had an explicit file/scope boundary.
- [ ] No generated files, plans, secrets, or unrelated paths entered commits.
- [ ] Every agent commit was independently verified.
- [ ] Focused tests and compilation passed in the parent checkout.
- [ ] Specification and quality/security reviews ran before dependent tasks.
- [ ] External execution is reported only when observed directly.

## Supporting reference

See `references/branch-recovery-and-verification.md` for a concise command recipe and status checks.