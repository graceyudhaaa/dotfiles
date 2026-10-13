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

### Plain-language requirements documents

When writing or revising a requirements note for a broad product and engineering audience, use plain, direct language. Simplify terminology when the user asks to make a document easier to understand; do not remove requirements or turn open decisions into assumptions.

1. Start with a short summary of the user-visible outcome, then group details under clear requirement headings.
2. Prefer common words and short sentences. Explain an unavoidable technical term at first use or add a compact glossary. Expand acronyms such as ADP, MUB, CTR, and UTM when the expansion is known; do not invent meanings or parameter values.
3. Distinguish confirmed source requirements from implementation choices that still need agreement. Label unresolved items plainly and keep them in a decision list.
4. Preserve source traceability, limits, edge cases, exclusions, acceptance checks, owners, and platform coverage. A simpler rewrite must retain the same meaning and testability.
5. Explain technical choices in terms of what each team does (for example, one service sends updates and another receives them), while retaining exact system names such as Polaris/Kafka and API where useful.
6. For user-facing tracking, explain what a tag measures; never present example UTM names or values as approved unless Analytics confirmed them.
7. After rewriting, compare the note against its source requirements section by section. Read the written file back and check that plain language did not blur what is required, optional, or undecided.

### Technical RFC layout and editing style

When revising an RFC or technical design note:

1. If the user provides an example and asks for the same structure, read the example and write down its top-level headings, order, and phase/subsection pattern before editing. Map the existing RFC content into that outline, then adapt heading wording to the subject. Match the document structure, not just its tone or vocabulary; do not keep the old outline and make cosmetic heading changes. Preserve the example's organization unless the user asks for a different one, while keeping this RFC's facts, decisions, evidence, unknowns, and requested actions accurate. Do not copy claims or boilerplate that do not fit.
2. Put the main motivation where readers will see it early (for example, in the summary and introduction), then give the supporting detail and links in the relevant body section. When an initiative responds to an incident, state the connection plainly, cite the observed evidence, and distinguish a scoped mitigation from a fix for the underlying incident or system-wide cause.
3. Prefer concrete wording over generic abstract labels. Use plain, natural language without stock introductions or repetitive transitions; humanizing an RFC does not mean changing its technical meaning, weakening precision, or inventing an author's personal voice. Avoid a term the user has explicitly rejected (for example, "simplifying") and choose wording that describes the actual proposal.
4. Keep each explanation next to the visual that explains it. For service dependency maps, use a repeated component pattern: component heading, short explanation, then its image (or image followed immediately by the explanation). Do not put all component explanations in one section and collect their diagrams in a detached section later.
5. Preserve image captions, source context, and request-flow order. After editing, read the revised outline and section 2 back: confirm the heading order matches the example, each explanation is adjacent to its correct image, and no diagram was orphaned or misattributed.

### Email draft formatting

When creating or revising an email draft in the vault, first inspect any user-provided exemplar and mirror its structure, heading style, level of detail, greeting/sign-off, and audience metadata. Treat the exemplar's format as the requested template rather than inventing a new email structure. Keep the draft clearly marked as unsent when implementation or validation evidence is incomplete; use explicit confirmation placeholders instead of asserting completion. Preserve the project-specific facts and evidence boundary while adapting the content to the exemplar's format.

### Closure-email drafts with repository evidence

When drafting a project or backlog closure email from a vault ticket, distinguish a status/update email from a final closure announcement. If external work remains (for example, a downstream S3 transfer, production verification, or ownership handoff), use update language and keep the draft unsent rather than opening with an unsupported "successful completion" claim.

1. Inspect a user-provided exemplar first and mirror its frontmatter audience metadata, greeting/sign-off, heading style, and level of detail. Preserve the exemplar's structure while replacing its domain content.
2. Capture user-reported operational facts explicitly as reported status; do not convert them into repository or live-execution evidence. Keep external-team or downstream work in a separate remaining-work statement.
3. For implementation lineage, inspect the relevant repository's `git remote -v`, branch state, merge history, and merge-commit messages. Merge commits often contain the authoritative GitLab MR IID and project path in a `See merge request ...!<iid>` line. Verify the merge commit with `git show -s --format=fuller` and retain the full SHA.
4. Record both the MR URL and direct merge-commit URL when available. Do not fabricate an MR URL from a branch name or a generic GitLab form URL; if authenticated web/API read-back is unavailable, label the evidence as repository-derived and preserve that limitation.
5. In the ticket note, separate repository evidence, user-reported status, and unverified production/downstream outcomes. Keep acceptance checkboxes for live deployment, external transfer, and production verification unchecked until independently confirmed.
6. Update the email draft, canonical ticket note, and project hub with reciprocal links and a concise evidence summary; read all changed notes back before reporting completion.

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

## Multi-ticket evidence report batches

When documenting several tickets for a report from local repositories plus Jira/GitLab/Datadog evidence:

1. Build an evidence matrix per ticket before writing: ticket status, repository/branch, implementation commits, merge requests, verified local tests, user-reported operational results, telemetry, and unresolved acceptance criteria.
2. Keep one canonical ticket note per requested ticket. Create missing ticket notes rather than burying evidence in a generic project summary, and add exact wikilinks to the work-board/index note.
3. Search exact ticket keys first, then implementation terms and neighboring tickets. Ticket keys may be absent from commit subjects or repository filenames; record the mapping as evidence-based and label indirect/parent-ticket associations explicitly.
4. Use Git history for implementation evidence, GitLab/MR data for delivery lineage, Jira for scope/status/comments, and Datadog for deployment/runtime evidence. Never substitute one evidence class for another: passing offline tests do not prove a live SageMaker run, and a Datadog deployment event does not prove business acceptance.
5. Record the strongest verified result for each ticket and a short limitation statement. If a test could not execute because the environment lacks a dependency, state that as unverified rather than converting committed tests or lock resolution into a passing result.
6. Preserve report-ready links and identifiers: repository URL, branch, commit SHA, MR number/URL, Jira URL, relevant environment, and telemetry timestamp. Redact tokens, credentials, role payloads, and secret resource values.
7. After writing, read every new and changed note back and verify the board/index links. A report batch is complete only when all requested tickets have a note, evidence status, and explicit follow-up/acceptance state.

## Datadog Deployment Validation and Bounded STG Load Testing

When a ticket asks to validate a newly deployed backend in staging and report the result in the vault, use `references/datadog-stg-deployment-load-validation.md`.

1. Resolve the canonical Datadog service identity with the service catalog before querying telemetry. User shorthand may map to a site-specific service name (for example, a backend may be suffixed by sitecode); do not silently use a similarly named gateway service.
2. Fetch the Jira ticket and existing vault notes first. Record the exact ticket summary, Jira status, environment, namespace/cluster when available, deployed version, and the UTC validation window.
3. Establish a read-only baseline before generating traffic: deployment/change evidence, recent APM spans, logs, and endpoint/resource names. If change tracking fails, record the failed lookup as a limitation; never convert missing change stories into evidence that no deployment occurred.
4. Require explicit readiness/authorization before live staging traffic. Keep the test bounded and non-production: fixed duration, fixed concurrency, known-safe endpoint and payload, no destructive callbacks or writes, and runtime-loaded credentials only. Prefer a health probe for availability plus a small authenticated business-path sample when that path is the actual acceptance criterion.
5. Distinguish gateway validation from backend validation. A public gateway health endpoint proves gateway reachability, not the backend business path; an authenticated pricing request exercises forwarding and backend behavior. State exactly which layer each test covers.
6. Capture request count, throughput, status/error counts, transport failures, latency percentiles, maximum latency, endpoint/resource, concurrency, duration, deployed version, and the exact Datadog explorer URLs. Query post-test logs/spans/metrics over the same UTC window and compare with the baseline.
7. Keep credentials, payload secrets, and secret-store values out of the vault. Report test results as independently verified only when the load generator and telemetry queries actually ran; label prior results or user reports separately.
8. Update the canonical ticket note (create it if missing), preserve Jira status unless an external transition was explicitly requested, leave unverified acceptance criteria unchecked, and read every changed note back. Include a concise limitation/follow-up section when full authenticated load or deployment attribution was not completed.

### References

- `references/datadog-stg-deployment-load-validation.md` — reusable preflight, bounded-load, telemetry, and vault-reporting procedure.

## Datadog Runtime Incident Documentation

When documenting a service error/root-cause investigation from Datadog, use the workflow in `references/datadog-runtime-incident-documentation.md`. Resolve the canonical service identity before querying telemetry; service names may differ from the user's shorthand and related worker services may appear separately. Record the exact UTC window, environment, endpoint, error count, total volume, version distribution, host distribution, hourly onset pattern, representative trace ID/deep link, and downstream dependency chain. Prefer aggregate APM spans for counts and latency, raw spans plus a full trace for mechanism, and logs for exception text; do not infer an application exception when logs are empty. Separate confirmed evidence from a likely root cause, explicitly record ruled-out paths (for example, successful downstream HTTP/DynamoDB spans), and preserve failed change-tracking or incident lookups as limitations rather than treating missing results as proof that no change occurred. Include the exact Datadog explorer URLs returned by the queries and read the final vault note back after writing.

For upstream-latency incidents, extend the investigation before writing the note:

1. Separate upstream HTTP failures from upstream latency. A dependency span marked `status:ok` or HTTP 200 can still be the cause when its duration consumes the caller's timeout/latency budget. Record both status and duration.
2. Retrieve one end-to-end trace containing the caller, upstream service, and datastore span. Record the trace ID, deep link, resource names, durations, status codes, versions, and host tags. Use a second slow upstream trace when the primary failure trace is sampled or truncated.
3. Quantify the dependency chain with aggregate APM spans: request count, p95, average latency, and error counts by resource/status. Do not call a downstream service "the cause" from a single trace alone; corroborate with distribution, multiple hosts, and version/time patterns.
4. Assess server load separately from request load. Query CPU usage, CPU limits, memory usage, memory limits, throttling, and Kubernetes load for both caller and upstream, grouped by host/pod where available. Request counts or latency are not CPU/memory evidence.
5. If metrics are unavailable, state that resource saturation is unverified and use deployment manifests only as capacity context. Never convert replica counts or resource limits into observed utilization.
6. For code attribution, require a source file/line, exception stack, or an independently verified repository checkout at the deployed commit. A span name such as `module.handler` identifies a code section to inspect, not a proven failing line. Do not use an unrelated stack trace from another endpoint/repository as the incident cause.
7. Preserve telemetry limitations explicitly: empty logs, truncated traces, unavailable metrics, failed change-story queries, and missing source repositories each reduce RCA confidence. Keep the likely root cause separate from confirmed evidence.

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

## Scope Control for Repository-Backed Project Updates

When a request spans a repository plan, implementation documentation, and vault notes, anchor new content to the active repository branch and current implementation rather than adjacent historical work.

1. Verify the active branch, runtime path, and renderer from repository evidence before writing. Use the user's explicit corrections to settle the scope.
2. Keep newly authored plans and notes focused on the requested ticket, branch, and technology. Do not pull in a neighboring ticket or proposed replacement technology merely because an older vault note links it.
3. Preserve pre-existing historical sections when appending updates. A scope correction applies to the new work; do not erase prior history unless the user explicitly asks for cleanup.
4. For event-payload test plans, preserve the outer envelope and exact field names in a sanitized example. Distinguish the message shape from the normalized renderer input, document unresolved adapter boundaries, and never imply current support before code proves it.
5. For offline image-service tests, mock the service function at the consumer's import boundary and return deterministic local images. Mock downstream upload/publish functions too, and explicitly assert that no network call escapes.
6. Mark these items as planned until tests run. Keep deployment readiness separate from documentation completion.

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

## SageMaker Training Metric Evidence

When adding quantitative evidence from a SageMaker retraining pipeline to a vault note, use `references/sagemaker-training-metric-evidence.md`. Prefer independently verified AWS execution evidence over repository-only claims. Select the relevant successful pipeline execution, enumerate its steps, describe the training Processing Job, paginate CloudWatch log events before aggregating metrics, and verify final S3 artifacts. Preserve the distinction between training loss, validation metrics, execution success, and downstream serving readiness; do not infer model quality from pipeline success alone.

When the evidence request also includes operational cost, extend the investigation beyond the successful execution: enumerate all PRD and STG executions in the requested date window, classify failed/stopped/succeeded executions, and query Cost Explorer by the exact `sagemaker:pipeline-execution-arn` tag. Report successful-run, failed-retry, stopped, STG, and combined totals separately; include the Cost Explorer date scope, end-date exclusivity, `UnblendedCost` estimate caveat, and the count of executions with non-zero tagged cost. Match the relevant `USAGE_TYPE` (for example, `APS1-Processing:ml.c5.2xlarge`) to the Processing Job instance type and compare billed hours with the actual job start/end duration when that level of evidence is requested. For development-environment cost, use CloudTrail `CreateApp` history to identify the actual Code Editor workspace and instance over the development period, then match the corresponding `APS1-Studio:CodeEditor-<instance>` usage type; state clearly when Cost Explorer is account-level rather than resource/tag-specific, and exclude or separately identify Studio EBS volume usage. Never present a successful PRD run as representative of retry, STG, or editor cost, and use a calculation tool for subtotals, differences, and ratios.

For user-requested vault evidence updates, read the target note first and use an append-only targeted patch: do not rewrite or normalize existing prose. If an earlier appended fact is disproven, correct only that assistant-added section and preserve the user's original content. Read the note back after every write and report the exact evidence scope and limitations.

## Supporting Reference

See `references/project-documentation-update.md` for a compact reusable template and a concrete checklist for artifact archival and CI/CD follow-up documentation. For Datadog dependency-latency RCA, load `references/datadog-upstream-latency-and-code-attribution.md`. For SageMaker training evidence, load `references/sagemaker-training-metric-evidence.md`.
