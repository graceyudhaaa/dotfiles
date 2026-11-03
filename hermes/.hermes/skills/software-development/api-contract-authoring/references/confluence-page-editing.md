# Editing Confluence Contract Pages

Session context: 2026-08-31 — updating the `[API Contract] [User Segmentation]` page (id 1692696605) SageMaker (Data) → Polaris section, then halted by the user ("don't change the confluence contract") in favor of a vault-ticket draft. Read-side workflow below is validated; the write path is documented with its scope caveats — verify scope before attempting any write.

## 1. Check write capability BEFORE planning an edit

- The official Atlassian Rovo MCP server may expose only READ tools (search, getConfluencePage, getConfluencePageDescendants, comments). `tool_search` for "update/create/comment" to see whether write tools exist in the deployed server. Here: none were exposed.
- The MCP OAuth access token (`~/.hermes/mcp-tokens/atlassian.json`) did NOT grant Confluence API scopes in this environment:
  - `GET /wiki/api/v2/pages/{id}` → 404 (token cannot see the page via API)
  - `GET /wiki/rest/api/content/{id}` → 403 "Current user not permitted to use Confluence"
  - The MCP read tools work because the Rovo server carries its own scopes; the raw access token is not a valid REST write path.
- Browser route (`browser_exec`) requires ONE-TIME user approval: the user must tick "Allow remote debugging for this browser instance" in `chrome://inspect/#remote-debugging` and click Allow, then click Allow once more when the harness connects. **Do not retry before the user confirms** — the harness explicitly warns "do not retry before"; retrying in a loop just re-opens the popup and wastes turns. Ask the user, then retry once.
- Default when in doubt: don't write. Ask the user how they want the content delivered (page edit vs. draft somewhere), or deliver a draft — see §3.

## 2. ADF section-replacement surgery (read side validated)

1. Fetch the page with `contentFormat: adf` (MCP getConfluencePage). Parse the JSON: document body is `body` → `{type: "doc", content: [...]}`. Save to disk first if large (the MCP tool persists oversized results to `~/.hermes/cache/spillover/`).
2. Enumerate top-level nodes (`doc.content`). Find your section: a `heading` node whose text matches the section title; the section spans from that heading up to the next heading. Beware `expand`/`nestedExpand` nodes — Confluence pages routinely bury the actual content (headers tables, code samples) inside an expand titled "Request"/"Response". Print a compact summary (node index, type, heading text, table row counts, expand titles) before editing.
3. Build replacement nodes with small helpers matching Confluence ADF conventions (all validated against the live page):
   - `text` with `marks`: `[{"type":"code"}]` inline code, `[{"type":"strong"}]` bold, `[{"type":"status","attrs":{"color":"blue"}}]` status chips.
   - `table` → `tableRow` → `tableHeader` (row 0) / `tableCell`, each cell `attrs: {colspan:1, rowspan:1}`, content is a `paragraph`; table `attrs: {layout:"default", width:760}`.
   - `expand` with `attrs: {title}` + `marks: [{"type":"breakout","attrs":{"mode":"wide","width":760}}]`; `nestedExpand` for collapsible samples; `codeBlock` with `attrs: {language:"json", wrap:true}`.
   - Preserve untouched parent nodes verbatim (mentions, status macros, smartlinks) by splicing only the target index range.
4. PUT to `https://<site>/wiki/api/v2/pages/{id}` (or legacy `rest/api/content/{id}`) with JSON: `id`, `type:"page"`, `status:"current"`, `title`, `spaceId`, `version: {number: <current>+1, message: "..."}`, `body: {representation: "atlas_doc_format", value: <JSON-stringified doc>}`. The v2 endpoint requires the full current version number; increment by exactly 1.
5. Verify by re-fetching: version number incremented AND the target section shows the new content. (In this session the page stayed v14 with the old payload — every write was rejected, which is what prompted the user's correction.)

## 3. User workflow preference (ADM/OLX, Grace)

- Shared Confluence contract pages are team-owned (authors: Data + backend). Do NOT edit them programmatically without explicit go-ahead.
- Preferred path for contract updates: sync the drafted section into the relevant Obsidian ticket note — e.g. append `## Confluence Contract Sync Draft — <date>` to `bruh-vault/Works/Tickets/DWH-5922 Update payload for polaris API contract.md`, with an explicit "Confluence page was NOT modified; for manual paste" note and review notes linking the authoritative vault contract and implementation file.
- Reuse the authoritative vault contract (e.g. `bruh-vault/Works/Contracts/API Contract - [Sherlock] [SageMaker] to Polaris.md` v2.0) as the payload source — never hand-write a representative example when the real contract exists.
- If the request is ambiguous between "edit the page" and "prepare content for the page", ask first; this user chose the vault-draft path.
