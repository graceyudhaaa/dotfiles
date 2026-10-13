---
name: quarterly-report-evidence-drafting
description: "Use when drafting quarterly reports from Sheets and vault."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [quarterly-report, IPP, Google Sheets, Obsidian, Jira, GitLab, evidence]
    related_skills: [google-workspace, obsidian, atlassian-integrations]
---

# Quarterly report evidence drafting

Use this skill when a user asks to create or update a quarterly, midyear, fullyear, IPP, or backlog-based performance report using Google Sheets and an Obsidian vault.

## Core workflow

1. Identify the source report/template sheet and the target backlog sheet. Read metadata and the relevant tabs before drafting.
2. Identify the exact user-owned backlog task. Do not silently broaden a singular task into every related project. If the task is ambiguous, use the vault’s linked ticket and PIC/assignee fields to select the strongest match; disclose related work separately.
3. Read the corresponding vault ticket, project notes, status updates, implementation notes, and existing email/report drafts.
4. Mirror the source report’s structure rather than inventing a new format. Typical fields are activity, category, stakeholder/user, type, period, evidence, and planned/achieved/additional/total summary fields.
5. Break a compound task into explicit subtasks. Each subtask should have its own ticket, scope, status, and evidence.
6. Build an evidence matrix before writing. Separate Jira/ticket, GitLab MR, exact commit, test/lint/type-check, staging/production execution, and documentation/contract evidence.
7. Preserve literal identifiers exactly as found. Never fabricate MR numbers, commit hashes, URLs, deployment results, or production outcomes. If no link is recorded, write “not recorded in the reviewed evidence.”
8. Distinguish repository/offline evidence from external execution evidence. A passing test or merged commit does not prove AWS, SageMaker, Polaris, production, or stakeholder sign-off.
9. Draft the report in the vault under a stable quarterly-report directory. Do not modify the source Google Sheet unless the user explicitly asks and confirms the write.
10. Re-read the created note and verify that every named ticket, MR, commit, count, and percentage is internally consistent.

## Scope and status discipline

- Treat the Google Sheet as the source of truth for backlog classification and current spreadsheet status, but use vault notes for detailed evidence and caveats.
- If the sheet says Done/Complete while vault notes show unverified execution, retain the sheet status and mark the report achievement as provisional or pending reconciliation.
- Use conservative percentages when acceptance criteria are only partly evidenced. Explain the denominator and why the percentage is provisional.
- For related work outside the parent task, add a clearly labeled “Additional/related support” section instead of merging it into the primary task’s completion count.
- Keep production rollout, live API calls, staging sends, model registration, and stakeholder approval as separate checklist items unless directly evidenced.

## Google Sheets and authentication

- Check authentication before reading Sheets.
- If system Python is externally managed or lacks pip, use a user-space `uv` virtual environment and install Google API dependencies there; do not alter system Python.
- Read only relevant tabs/ranges to avoid Sheets read quota exhaustion. Prefer one metadata call followed by targeted range reads rather than iterating every tab.
- When the OAuth token is revoked, use the documented reauthorization flow, then continue with the same target spreadsheet IDs.

## Vault output conventions

- Use YAML frontmatter with title, status, period, owner, source URLs, related ticket IDs, and tags.
- Use Obsidian wikilinks for vault notes and full clickable URLs for Jira/GitLab/Google sources.
- Keep draft status explicit when evidence is incomplete.
- Include a finalization checklist for missing production verification, sign-off, or links.
- Keep the user-facing completion message concise: absolute vault path, what was added, and principal evidence caveats.

## Supporting reference

See `references/evidence-matrix-example.md` for a reusable evidence table and evidence-language rules used when a task spans contracts, implementation, CI/CD, staging, and production.
