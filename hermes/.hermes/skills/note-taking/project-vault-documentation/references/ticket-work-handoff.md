# Ticket Work Handoff

Use this procedure when work moves from one Jira-backed vault ticket to another.

1. Treat the request as a documentation handoff unless the user explicitly asks to change Jira or frontmatter status.
2. Read the source and target notes and identify which implementation, deployment, and validation evidence belongs to the target ticket.
3. Transfer only relevant context to the target note; preserve the source implementation note as historical context.
4. Add reciprocal wikilinks between source and target notes.
5. Move the target card to the requested kanban column and remove the obsolete source card only when the work is genuinely being re-tracked.
6. Keep Jira status, local frontmatter status, acceptance criteria, and validation states visibly distinct. Do not mark the target Done merely because work was discussed or a user reported completion unless the user explicitly requests it or the evidence supports it.
7. Preserve security hygiene: do not copy credentials, tokens, or secret payloads.
8. Read every changed note and the kanban back to verify links, card placement, and completion states.
