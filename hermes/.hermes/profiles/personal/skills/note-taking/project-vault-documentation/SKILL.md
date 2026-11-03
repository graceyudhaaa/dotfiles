---
name: project-vault-documentation
description: "Use when documenting project updates in an Obsidian vault."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [obsidian, project-management, tickets, documentation, delivery]
    related_skills: [obsidian]
---

# Project and Ticket Documentation in Obsidian

## Purpose

Create durable, linked project documentation from repository history, implementation work, and user-reported delivery updates. Use this skill alongside the filesystem-first `obsidian` skill; the bundled Obsidian skill owns vault mechanics, while this skill owns project-documentation structure and evidence discipline.

## Trigger Conditions

Use when the user asks to:

- update a ticket or project note;
- write a project history or implementation summary;
- record new requirements, blockers, acceptance criteria, or follow-up work;
- connect a ticket note to a project write-up or implementation checklist;
- copy a cloud-backed planning artifact into the vault while preserving the source.

For cloud-to-vault snapshots, follow `references/cloud-to-vault-snapshot.md`: inspect for existing notes first, create a collision-safe snapshot instead of overwriting context, preserve the canonical source URL, and verify copied row counts and the final source row. If the user asks to "sync anything related" across a project/quarter rather than requesting a verbatim archive, create a linked index plus concise source-note snapshots: preserve page IDs, versions, dates, URLs, status rows, decisions, risks, and open contradictions, while leaving Confluence authoritative. Search both exact feature terms and adjacent implementation terms (for example, seller segmentation, user segmentation, coupon personalization, Polaris, MoEngage, and team status pages), then exclude pages outside the requested quarter explicitly.

## Workflow

1. Resolve the concrete vault path before using file tools. Prefer the user's known vault path or `OBSIDIAN_VAULT_PATH`; never pass unresolved shell variables to file tools.
2. Locate the target ticket/project notes by filename and content search. Read them fully enough to understand existing status, headings, checklists, links, and prior updates.
3. Identify the documentation scope. If the request is documentation-only, do not modify repository code, CI, deployment state, or external tickets.
4. Separate evidence classes:
   - repository evidence: commits, tests, diffs, branch state, and verified command output;
   - user-reported evidence: explicitly label successful runs or operational facts supplied by the user;
   - planned work: requirements and follow-ups that must remain unchecked until implemented and verified.
5. For a multi-part follow-up, create a dedicated implementation-steps note under the relevant project/ticket folder. Include the ticket number in the filename, title, frontmatter, and references.
6. Update both the ticket note and project write-up with a concise latest-update section. Link the dedicated implementation note from both notes and link the ticket/project notes back from the dedicated note.
7. Convert vague placeholders into concrete acceptance criteria and follow-up items. Capture exact formats, environment names, branch rules, job sequencing, approval boundaries, and validation expectations.
8. Preserve security hygiene. Do not copy API keys, tokens, passwords, connection strings, or secret payloads into notes. Redact sensitive operational error detail when restating blockers.
9. Use targeted patches for existing notes and `write_file` for a new note. Avoid broad rewrites that can disturb unrelated Markdown or frontmatter.
10. Read every changed note back after writing. Verify that links resolve by exact note title, completed/planned checklist states are accurate, and no accidental malformed Markdown was introduced.

### Quarter-scoped Confluence project synchronization

For a request to synchronize a project across a quarter:

1. Establish the quarter from the current date or the user’s explicit wording; record the cutoff in the index note.
2. Search Confluence with several adjacent terms, not only the exact project title. Include the platform/API name, downstream product, data pipeline, and team-status vocabulary.
3. Inspect existing vault notes before creating files. Prefer a collision-safe `Confluence Q<year> snapshot/copy` name when an existing note contains prior context.
4. Retrieve the primary RFC/PRD/API pages and the dated team status pages that contain delivery evidence. A status-page row is valid project evidence even when it is not a dedicated project page.
5. Create one index/synthesis note and separate source notes for substantial RFCs, PRDs, API contracts, and status-history batches. Every source note needs source URL, page ID when available, source version/date, snapshot date, and an explicit statement that Confluence remains authoritative.
6. Preserve the status trail as dated completed/current/next work; do not collapse it into an undated claim. For seller/user segmentation programs, capture data-pipeline work and platform/Commons work separately because they can progress at different speeds.
7. Record contradictions between documents as open reconciliation items instead of silently selecting one interpretation (for example, delta versus snapshot sync or disable versus All Users fallback).
8. Include reciprocal vault links from the index to all source notes and links to pre-existing related tickets/contracts. Verify the exact set of created files and source URLs after writing.

Do not call a broad summary a verbatim archival copy. If full fidelity is required, preserve all nonempty source rows/content; otherwise label the artifact as a curated snapshot and retain the canonical Confluence URL.

When a user provides an updated contract note and asks to update all related project contracts without touching code or external systems:

1. Treat the provided note as the authoritative payload source and enumerate the complete artifact set before editing: publisher contract, full integration contract, quick reference, contract index/README, and ticket deliverable note.
2. Normalize every contract artifact for breaking schema changes, not only the main payload example. Check field names, nested object shapes, required headers, callback/unwrapped envelope shape, retry/idempotency wording, catalog counts, examples, checklists, and cross-document links.
3. For catalogs, parse and deduplicate exact keys from the authoritative note, preserve only its supported group/category combinations, and verify set equality between the source and the canonical catalog. Do not infer missing combinations or retain stale totals such as an old cross-product count.
4. Reconcile links against exact vault filenames. Filenames containing square brackets are especially easy to mis-target; verify every link target exists after editing.
5. Keep implementation notes and repository code unchanged unless the user explicitly includes them in scope. Record the update as documentation-only and leave staging, production, AWS, Polaris, and external-ticket actions unchecked unless independently verified.

### Jira-Backed Ticket Synchronization

When the source of truth is Jira and the destination is an Obsidian work board:

1. Scope the Jira query explicitly by project/board, assignee, status category, and issue type. Treat "backlog" as an interpretation and state it when the request could also mean all unresolved work.
2. Use the Jira issue key and exact summary as the canonical note filename, note title, and board wikilink. Include a direct Jira browse URL in the note.
3. Reconcile existing informal board cards conservatively. Rename a card only on an exact Jira summary match; when the rename introduces a `[[KEY summary]]` wikilink, create the backing note too (or keep the plain card text) so the link resolves — never point a wikilink at a nonexistent note. Preserve unrelated or unmatched cards instead of guessing. Add a new card for a matching Jira issue that has no existing card.
4. Create new notes from the repository's ticket template, filling only fields verified from Jira or repository evidence. Leave reporter, due date, story points, business context, acceptance criteria, technical details, and validation unchecked/blank when unknown.
5. Update the frontmatter `status:` field — and any stale "Current Jira status: ..." body line — on every note whose Jira status changed, including tickets that have been Done for a while but were never normalized.
6. Exclude issue types outside the requested scope (for example, Epics when the user asks for tasks), and mention exclusions in the completion summary.
7. After writing, read every created note and the board back. Verify frontmatter, exact wikilink targets, ticket keys, Jira URLs, and that no unrelated board cards were changed.
8. Map kanban columns to the Jira BOARD section, not to the status name: an unstarted issue with status "To Do" usually sits in the Jira backlog and belongs in the kanban "Backlog" column, while an unstarted issue planned into the open sprint belongs in "To Do" — the kanban "To Do" column also hosts Jira cards. Split with sprint JQL (`sprint in openSprints()` vs `sprint is EMPTY OR sprint not in openSprints()`); the Atlassian MCP search tool drops the `sprint` field when requested. Frontmatter `status:` mirrors the Jira status field and can differ from the board column. If the user references a card missing from the assigned-issue results, search `created >= "<date>"` without an assignee filter — new tickets are often still unassigned; verify reporter/assignee before adding.
9. When asked to synchronize Jira descriptions/comments into existing vault tickets, first inventory every canonical `DWH-<number>` note by ticket key, then fetch each issue with `description` and `comment` fields. Treat null descriptions and empty comment arrays as valid no-op results; do not manufacture content for them. Preserve existing note content and add a clearly delimited `## Jira Sync` section with the source key, comment ID/date/author where available, and a synchronization date. For very large histories, retain the existing detailed vault material and record a concise synchronization marker only when the material is already represented; do not claim verbatim archival if only a summary was written. Avoid treating supporting write-ups/duplicate notes as separate ticket notes unless they are explicitly in scope.

Oversized MCP results: Atlassian `searchJiraIssuesUsingJql` responses for ~100 issues exceed 100KB and are persisted to `/tmp/hermes-results/call_*.txt` instead of returning inline. The file is double-encoded JSON (`{"result": "<json string>"}`) — parse with a small script (`json.loads` twice, reduce to compact rows of key/summary/status/priority/updated, print a table) rather than reading the raw file into context. Request only needed fields with `responseContentFormat: "markdown"` to keep output small.

For the validated JQL, cloudId, Jira-status→kanban-column mapping, and parse-script pattern, see `references/jira-ticket-vault-sync.md`.

## Integration-limit and throttling updates

When a downstream team provides a new operational contract requirement, record it as a dated, explicitly attributed requirement rather than silently treating it as implemented behavior. For per-user mutation limits:

1. Define exactly what counts toward the limit (for example, `add_segments` plus `remove_segments` operations), and distinguish a per-user limit from a whole-request user-count or payload-size limit.
2. Document the chunking rule with a concrete example, such as 60 operations becoming chunks of 50 and 10. Preserve user identity across chunks and state whether chunks are separate entries in one request or separate messages/batches; do not infer this when the downstream contract is ambiguous.
3. Record throttling requirements separately from retry backoff. A configurable inter-batch delay intended to prevent flooding is not the same as exponential retry delay after failure.
4. Mark the requirement as requested/planned until repository implementation and focused tests verify it. Keep the configured delay, ordering expectations, retry interaction, and staging validation as explicit follow-ups when they are not yet specified.
5. Update every affected contract artifact (publisher, end-to-end integration, and ticket/project note), then read each changed note back and check that headings, cross-links, and completion states remain consistent.

### References

- `references/integration-limit-and-throttling.md` — reusable documentation pattern and verification checklist for downstream per-user limits, chunking, and inter-batch throttling.

## Recommended Documentation Shape

A ticket update should contain:

- current status and a dated/latest update;
- concise summary of completed work;
- blockers and operational prerequisites;
- acceptance criteria;
- current validation evidence;
- decisions and links;
- follow-up work.

A dedicated implementation note should contain:

- ticket-linked frontmatter;
- context and current state;
- one section per requirement;
- concrete implementation constraints;
- suggested implementation order;
- acceptance checklist;
- references to the ticket and project write-up.

## Evidence and Status Rules

- Do not mark a requirement complete merely because it is documented.

### Kanban move versus ticket completion

When the user says to move a ticket after discussing completion, interpret the request as a board-card move unless they explicitly request changing Jira/frontmatter status or checking the card. Move the wikilink to the requested kanban column, preserve the existing Jira/frontmatter status when external status is not being changed, and document verified deployment evidence separately in the ticket note. Do not silently mark all acceptance or validation checkboxes complete merely because production traffic was observed; distinguish initial rollout evidence from sufficient post-deployment monitoring.

### Deployment incident root-cause updates

When documenting a deployment failure whose initial diagnosis is later corrected:

1. Preserve the exact observed error and the deployment scope (repository/application, release, namespace, chart, branch/ref, and rollback flags).
2. Explicitly label the diagnosis as corrected when new evidence supersedes an earlier hypothesis; do not leave the earlier hypothesis presented as fact. Record both the old hypothesis and the evidence that disproved it when that distinction matters.
3. Trace the value through the full rendering boundary: source commit/image/pipeline metadata → shared CI/deployment flow → generated Helm values → chart helper/template → Kubernetes field. Distinguish the value's semantic source from the template that failed to preserve its type.
4. Separate a durable fix from a tactical unblocker. For numeric-only commit/image tags, prefer string coercion plus a Kubernetes-safe prefix or quoting in the shared values/chart flow; document an empty/blank commit only as a temporary workaround, never as the root-cause fix.
5. Record protected-branch constraints and the approved delivery path (feature branch plus merge request) rather than implying direct commits to `main`/`develop`.
6. Keep production action status explicit: a rendered template, local test, user-reported deployment, and verified production rollout are different evidence classes. Do not mark retry/rollout complete unless it was actually performed and verified.
7. Redact credentials and unnecessary personal data while retaining the exact nonsecret validation error needed for future debugging.

### Dry-run evidence for data and integration updates

When recording an offline dry run that estimates an external publish:

1. Name the exact current and comparison input artifacts, including dates and repository/vault paths where useful.
2. Record separate cardinalities for source rows, mutation records/messages, and nested operations (for example, additions and removals). Do not describe a mutation-record count as the number of segment changes.
3. State which business dimensions are included in the mutation count, especially positive/negative state pairs such as `HAS_PURCHASE_*` and `HAS_NOT_PURCHASE_*`, alongside behavior segments when applicable.
4. Record the configured batch size and derived batch count separately from the mutation count.
5. Explicitly state the side-effect boundary: dry-run construction/validation occurred, but no external publish, AWS, staging, or production write occurred.
6. Preserve the exact command or a concise reproducible invocation in the note when it materially helps rerun the check; redact secrets and use a non-routable/dummy endpoint for dry runs.
7. Distinguish verified execution evidence (exit code, compilation, focused tests) from unavailable or out-of-scope checks; do not turn an offline dry run into a claim of live integration readiness.

- When the user says work is "done from our side," mark only the local ticket/index item supported by the evidence, add a dated completion note explaining what was completed, and keep external-team dependencies or follow-up tickets separate and unchanged.
- Do not convert a user-reported successful run into repository test evidence; record it as reported operational status unless independently verified.
- Keep deployment, production triggers, live integrations, and manual verification unchecked unless the user explicitly reports completion or tools verify it.
- When a prior validation result is reused, preserve its scope, such as offline tests versus live staging validation.

## Vault Reorganization

When the user authorizes organizing or moving work notes, treat the task as a filesystem-and-link migration rather than a content rewrite:

1. Inventory the target subtree before moving anything, including loose project/source notes, existing hub READMEs, ticket/contract/query/draft/diagram folders, and overlapping kanban boards.
2. Move only clearly classifiable notes into stable class-level folders: `Works/Projects/<Project>/README.md` for the hub, `Source/` for cloud snapshots/copies, `Tickets/` for Jira-backed work, `Contracts/` for API/integration artifacts, `Queries/` for queries, `Email Draft/` for drafts, and `Excalidraw/` for diagrams. Preserve ambiguous or unrelated cards/notes rather than guessing.
3. Update navigation indexes and moved-note links after the moves. Use explicit path-qualified wikilinks in hub indexes where duplicate basenames or cross-project references could be ambiguous; relative links are acceptable inside a project when their target is unambiguous.
4. Keep canonical external sources authoritative and preserve snapshot/source metadata. Do not silently merge duplicate kanban boards; document their distinct roles and leave both intact unless the user explicitly asks to consolidate them.
5. Verify the migration by listing the resulting project tree, reading every changed hub/index note back, searching for stale old paths, and checking that every new destination exists. Report any unresolved pre-existing links separately from migration-caused issues.

## Common Pitfalls

- Editing only the project write-up and leaving the ticket disconnected.
- Creating a note without a ticket-numbered filename or reciprocal wikilinks.
- Treating a requested CI/CD design as implemented CI/CD.
- Assuming a conventional `develop` branch exists when the user says it does not.
- Marking production automation complete without recording its branch/ref and approval policy.
- Copying sensitive ARNs, secret payloads, or credentials from logs into durable notes.
- Failing to read every canonical ticket note before editing, so Jira comments are synchronized into only a subset of the vault.
- Appending a second sync section on reruns; use a stable per-key marker such as `<!-- jira-sync:DWH-1234 -->` and replace that section on refresh.
- Confusing a Jira description with a Jira comment; preserve them under separate headings and retain comment metadata.
- Summarizing a large Jira comment history while reporting that every comment was copied verbatim.
- Inserting Jira-sourced secret material, personal credentials, or unnecessary requester PII into durable notes.

## Verification Checklist

Before reporting completion:

- [ ] All target notes were read before editing.
- [ ] New note has ticket number, clear title, and correct frontmatter.
- [ ] Ticket and project write-up link to the new note.
- [ ] New note links back to the ticket and project write-up.
- [ ] Completed, reported, and planned work are clearly distinguished.
- [ ] Acceptance criteria and follow-up items are concrete.
- [ ] No credentials or secret payloads were added.
- [ ] Every changed note was read back successfully.
- [ ] For Jira comment/description sync, every canonical ticket key was inventoried and reconciled against Jira.
- [ ] Null Jira descriptions and empty comment arrays were intentionally left unchanged.
- [ ] Sync sections are idempotent and distinguish verbatim content from summaries.

## Supporting Reference

See `references/project-documentation-update.md` for a compact reusable template and a concrete checklist for artifact archival and CI/CD follow-up documentation.
