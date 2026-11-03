# Jira-to-Obsidian Ticket Sync Reference

## Validated pattern (DWH board, astradigitalmobil, Aug 2026)

Used repeatedly (2026-08-11, 2026-08-18) for the recurring request "sync my DWH backlog to the vault".

1. Query Jira with explicit project, assignee, and issue-type filter:

   ```jql
   project = DWH AND assignee = currentUser() AND issuetype != Epic ORDER BY statusCategory ASC, updated DESC
   ```

   - cloudId: `310d0a8c-2a75-4afe-9563-2467bb27ce17` (the site hostname, e.g. astradigitalmobil.atlassian.net, also works as cloudId).
   - Request only needed fields (summary, status, issuetype, priority, project, updated) with `responseContentFormat: "markdown"`, `searchResultMode: "issues"`, maxResults 100.
   - statusCategory ASC order puts Done first, then In Progress, then To Do — the non-done backlog usually fits in the first page; check `isLast` and page with nextPageToken when it does not.

2. Parse oversized results with a script, not by reading them. A 100-issue response is ~300KB and is persisted to `/tmp/hermes-results/call_*.txt`. The file wraps the payload as a string: `json.loads()` the outer object, then `json.loads()` the inner `result` string. Reduce to compact rows (key, summary, status, statusCategory, type, priority, updated) and print a fixed-width table. Write the parser with write_file and run it via `python3` in terminal so the bulk stays out of context.

3. Column mapping: the kanban column mirrors the Jira BOARD section, NOT the status name (user-corrected 2026-08-18: tickets with status "To Do" were wrongly placed in the kanban "To Do" column; they actually sit in the Jira backlog). On a scrum-style board, sprint membership is the discriminator:

   - Jira status "To Do" + NOT in an open sprint → kanban "Backlog" column
   - Jira status "To Do" + in an open sprint → kanban "To Do" column (the kanban "To Do" column is NOT reserved for non-Jira/personal cards — Jira items go there too)
   - In Progress → In Progress; Review → Review; Done → Done; Dropped → Dropped
   - Frontmatter `status:` mirrors the Jira status FIELD (e.g. Todo) and can legitimately differ from the board column.

   Determine sprint membership with JQL — the Atlassian MCP `searchJiraIssuesUsingJql` tool silently drops the `sprint` field when listed in `fields`, so JQL filters are the reliable discriminator:

   ```jql
   ... AND sprint in openSprints()                             # in the active sprint
   ... AND (sprint is EMPTY OR sprint not in openSprints())    # in the backlog
   ```

4. Diff against the board and `Works/Tickets/`:
   - New ticket → create `<KEY> <exact summary>.md` from the vault ticket template; fill only verified fields (key, exact summary, project, issue type, priority, status, Jira browse URL). Body pattern: "Jira backlog task: <summary>. Current Jira status: <status>." plus the blank template skeleton. Frontmatter: status, category: Task, original ticket code, projects: Data (DWH), priority, tags [work, ticket, jira, dwh].
   - Existing note → patch frontmatter `status:` to the Jira status and any "Current Jira status: X." body line. Normalize long-done tickets too — Done-column notes often still say Todo.
   - Informal cards → rename only on exact summary match; if the rename yields a `[[KEY summary]]` link, create the note so it resolves, otherwise keep plain text (never leave a dangling wikilink). Preserve unmatched cards verbatim and list them in the summary (e.g. "Motorcycle pricing tidying up").
   - Exclude Epics and mention the exclusion in the final summary.

5. New-ticket discovery: when the user references a card that is not in the assigned-issue results (e.g. "add my new backlog card"), search by creation window WITHOUT an assignee filter — new tickets are often still unassigned:

   ```jql
   project = DWH AND created >= "2026-08-18" ORDER BY created DESC
   ```

   Check reporter/assignee to judge ownership before adding. Unassigned service-desk conversions (e.g. DWH-6027 "Ticket 11672 from Service Desk - Request access redshift", reporter != user, description carries requester/request details) can still be the intended card; state the ownership caveat in the reply and offer to remove it.

6. Ticket content: a recent `updated` timestamp does NOT mean the content changed — the description can be null and the update can be metadata-only (e.g. a component change). Fetch `description` and `comment` before claiming or enriching content, and add only fields actually returned (e.g. `component: Machine Learning Engineer`). Never invent business context.

7. Verify: read the board back, confirm every numbered wikilink resolves to an existing note (exact title match), grep `^status:` across the tickets dir, and confirm unrelated cards are untouched.

## Evidence boundary

Jira status/priority/project/type are external-source facts. Repository details require separate inspection and should not be invented from ticket titles. A broad informal card may be renamed only when the Jira mapping is unambiguous; otherwise preserve it and report the unresolved mapping.

## Common scope decision

If the user asks for "tasks," exclude Epics even when they are assigned and in To Do. Mention excluded issue types in the final summary so the result is auditable.

## bruh-vault conventions (user's setup)

- Vault: /home/grace_yudha/bruh-vault; board: Works/Work Tickets.md (kanban-plugin: basic, new-note-folder "Works/Tickets"); template: Templates/Tickets.md; notes: Works/Tickets/<KEY> <summary>.md.
- The board intentionally mixes Jira tickets with personal informal cards; the sync must not delete or renumber personal cards.
- Board columns: Dropped, Backlog, Blocked, To Do, In Progress, Review, Done.
