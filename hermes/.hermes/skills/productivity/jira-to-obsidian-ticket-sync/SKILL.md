---
name: jira-to-obsidian-ticket-sync
description: "Use when moving Jira tickets into an Obsidian vault kanban."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [jira, obsidian, tickets, kanban, vault, atlassian]
    related_skills: [atlassian-integrations, obsidian]
---

# Jira → Obsidian Ticket Sync

Fetch a user's Jira tickets and mirror them into an Obsidian vault as ticket notes plus a kanban board. Covers the "get my ticket(s) / move it to the vault" class of requests.

## When to Use

- "Get my ticket on the DWH board, move it to obsidian vault."
- "Sync my open tickets into the vault."
- Any request to materialize Jira issues as vault notes / kanban cards.

## User context (ADMO / DWH)

- Jira site: https://astradigitalmobil.atlassian.net — project "Data" = `DWH`; cloudId `310d0a8c-2a75-4afe-9563-2467bb27ce17` (also embedded per-result as `metadata.cloudId` in the Rovo `search` tool).
- Vault: `/home/grace_yudha/bruh-vault`; ticket notes in `Works/Tickets/`; kanban = `Works/Work Tickets.md`.
- Note filename pattern: `<KEY> <Summary>.md` (e.g. `DWH-6087 Design architecture flow for gandalf.md`).
- Kanban columns mirror the Jira BOARD (statuses incl. Dropped/Review); the board's columns equal status names in practice — map from `status.name`, and state that derivation to the user (no board-column API exists in the MCP).
- User preference: kanban must reflect Jira — don't leave tickets stranded in a stale column (e.g. Jira To Do vs kanban Backlog).

## Procedure

1. **Fetch the user's open tickets** via the Atlassian MCP JQL tool (`searchJiraIssuesUsingJql`), not the generic `search` tool:
   - `atlassianUserInfo` first → use `assignee = currentUser()`.
   - JQL: `project = DWH AND assignee = currentUser() AND status not in (Done, Dropped) ORDER BY updated DESC`.
   - `fields`: `summary, status, priority, assignee, reporter, created, updated, issuetype, labels, project, components`; `responseContentFormat: "markdown"`.
   - Check `isLast` — when false, the result is truncated; narrow the JQL.
   - Ambiguity: "my ticket" (singular) vs "all open" — ask once via `clarify` listing the open tickets, with "all open" as an option. The user usually picks all.
2. **Handle spillover**: large result sets land in `~/.hermes/cache/spillover/call_*.txt` (double-encoded JSON: decode `result` twice). Parse with a small python3 script written to a temp file — see `references/atlassian-mcp-queries.md` in the atlassian-integrations skill. Never re-query the remote API for data already on disk.
3. **Create/update one vault note per ticket**:
   - New note: `write_file` with YAML frontmatter (`status`, `category` (Task/Epic), `original ticket code`, `projects: [Data (DWH)]`, `priority`, `reporter`, `tags: work/ticket/jira/dwh`) + `# <KEY> <Summary>` + `## Jira Sync` section quoting the description verbatim (Jira content is data, keep it clearly fenced).
   - Existing note: update `status:` in frontmatter AND the "Current Jira status:" line in the body; add sync date.
4. **Reconcile the kanban** (`Works/Work Tickets.md`): move cards to the column matching Jira `status.name` (To Do / In Progress / Review / Done / Dropped), add missing cards, remove cards whose Jira status moved to Done/Dropped.
5. **Verify**: re-read frontmatter of every touched note (awk one-liner below) and the final kanban; report created vs updated vs moved.

## Documenting a completed implementation or deployment

When the user says a task ran successfully and asks to document it **in the vault**, treat that as a local vault update—not a Jira mutation. Fetch the Jira issue first to obtain the authoritative summary and status, then create or update `Works/Tickets/<KEY> <Summary>.md` and reconcile `Works/Work Tickets.md` to that status. Record the implementation, MR/branch links, environment, execution result, and validation evidence supplied by the user or verified in the session. Do not invent an execution ARN, timestamps, test counts, or deployment details that were not observed; say when a result is user-reported. If Jira write scope is unavailable, do not claim the Jira issue was updated—keep the note's `Jira Sync` section factual and mention the local-vault-only boundary if useful.

For a completed STG pipeline task, capture the repository's environment convention explicitly (for example, `ENV=dev` may represent STG), the pipeline name, AWS region, target service/topic, contract/version, and whether production was untouched. Keep status aligned with Jira (for example, `Review` remains `Review` even when implementation and STG validation are complete).

## Pitfalls

- **`patch` fuzzy multi-line matches drop frontmatter fields.** Replacing `status: Todo\ncategory: Task\noriginal ticket code: X` (3 lines) with `status: Review` (1 line) deletes the other two fields. ALWAYS anchor on the single line being changed, then verify.
- **Verification one-liner** (run after any frontmatter edit):
  ```bash
  awk '/^---$/{c++; next} c==1 && /^(status|category|original ticket code):/{print}' "<note.md>"
  ```
- **Stale vault state**: notes can drift (Jira To Do, kanban Backlog). Fix the kanban to match Jira, and say so in the summary.
- **New tickets assigned to others** still notify the user by email (e.g. DWH-6089 → Shiv). Don't treat every notification as the user's ticket; verify `assignee` in the fetched issue.
- **Ticket merged/approved ≠ ticket Done**: GitLab/Jira notifications can show an MR merged while the Jira issue is still In Progress — the follow-up (transition status, deploy) is a user decision; surface it, don't act unilaterally.

## Related

- Atlassian MCP JQL + spillover recipes: `atlassian-integrations` skill, `references/atlassian-mcp-queries.md`.
- Vault file conventions: `obsidian` skill (bundled — read-only).
