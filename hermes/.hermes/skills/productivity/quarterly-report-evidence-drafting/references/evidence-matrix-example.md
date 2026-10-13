# Evidence matrix for quarterly task reports

Use this table while drafting, then adapt it into the report as needed.

| Subtask | Ticket/Jira | MR | Commit(s) | Validation | External execution | Caveat |
|---|---|---|---|---|---|---|
| Contract/design | Jira URL and vault ticket | exact MR or `not recorded` | exact hash or `not recorded` | docs/tests | staging/prod if proven | sign-off status |
| Implementation | Jira URL and implementation note | MR URL | full commit URLs | focused tests, Ruff, type check | no live execution unless recorded | offline-only boundary |
| Deployment/CI | Jira URL | CI/deployment MR | deployment commit | YAML/contract checks | pipeline run, environment, result | environment mapping |
| Integration | Jira URL | integration MR | integration commit | payload or API checks | STG/PRD run, endpoint/topic, result | no production claim without direct evidence |

## Language rules

Prefer:

- “The vault records…”
- “The Q3 backlog marks the item as…”
- “Repository evidence verifies…”
- “STG execution is recorded as successful…”
- “Production execution is not recorded in the reviewed evidence.”
- “MR/commit identifier not recorded; not inferred.”

Avoid:

- Calling a task fully complete because its Jira status says Done when execution evidence is missing.
- Reusing a related MR as proof for another ticket without saying it is shared evidence.
- Turning offline tests into deployment or production claims.
- Filling missing MR/commit links with guessed URLs or hashes.

## Compound-task pattern

For a task such as “assist project and send data,” split into:

1. upstream logic/data preparation;
2. contract/schema definition;
3. payload/client implementation;
4. CI/deployment configuration;
5. STG integration execution;
6. production rollout or sign-off.

If a neighboring project (for example, another SageMaker pipeline) is requested later, append it under “Additional related support” and do not change the primary task’s completion denominator unless the user explicitly asks for a combined score.
