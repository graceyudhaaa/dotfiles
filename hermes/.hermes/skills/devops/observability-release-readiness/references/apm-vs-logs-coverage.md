# APM present, logs absent — the coverage split (Datadog)

Session-proven from verifying the ml-pricing STG deployment (DWH-6088, service `pricing`).

## The split

A service can be fully APM-instrumented in an environment while shipping **zero indexed
logs** for that environment. Answering "is it on Datadog?" requires checking spans AND
logs separately and reporting which one you verified. One healthy 200 trace is rollout
evidence, not coverage.

Observed: `service:pricing env:stg` → 704 APM spans in 3h (version-tagged, health 200s),
while `service:pricing` over 6h returned only 2 logs, both `env:prd` from the old version.
The namespace DID ship logs for other services (`kube_namespace:datascience env:stg` →
spectrum-* workers), so the absence was service/env-specific, not a global log gap.

## Identity chain that worked (no guessing)

1. `search_datadog_services(query="name:*pricing*")` → exact service identifier (`pricing`).
2. `get_change_stories` (service, env, window) → deployment story "version dd46c9bb",
   **priorVersion: 94b92d6b** — the story IS the identity evidence.
3. GitLab API: branch HEAD + `repository/commits/<sha>` → develop HEAD == image tag
   (`dd46c9bb` = the merge commit of the MR).
4. Spans filtered `service:<id> env:<env>` → confirm `version`, `image_tag`, `kube_deployment`,
   `pod_phase:running`, `kube_replica_set` on real spans, not the CI job URL.
5. Logs: same service, no env filter (discover which envs emit), then `kube_namespace:<ns>
   env:<env>` (does the namespace emit at all?).

## Consequence

If the env's logs aren't indexed, log-based verification (e.g. "payload present in logs")
must use the container's stdout path (`kubectl logs <pod>`) or the env's actual log sink
(Loki/ES) — say so explicitly instead of declaring the check failed or the service dark.
