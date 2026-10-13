---
name: helm-deployment-debugging
description: Trace Helm failures to values and repository ownership.
version: 0.1.0
author: Grace Yudha, Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [helm, kubernetes, deployment, ci-cd, debugging]
    related_skills: [project-vault-documentation, observability-release-readiness]
---

# Helm Deployment Debugging Skill

Trace Helm/Kubernetes deployment failures from the observed API error back through CI variables, deployment orchestration, generated Helmfiles, values overlays, and the chart template. Separate the repository that owns the bad value from repositories that merely forward it or can provide defensive chart hardening. This skill diagnoses and documents the failure; it does not authorize a production retry.

## When to Use

Use when a Helmfile, Helm, or Kubernetes deployment fails during rendering, validation, patching, rollout, or rollback, especially when:

- the error identifies an invalid field or rendered value;
- multiple repositories participate in the deployment flow;
- values are generated or overlaid by a deployment orchestrator;
- a generic chart is shared by many applications;
- the deployment uses `--atomic`, `--wait`, or a rollback path.

Do not use this as a substitute for application debugging when Kubernetes accepted the manifest and the failure is a container health, readiness, or runtime error.

## Post-Deployment Observability Check

A successful Helm/Kubernetes rollout is necessary but not sufficient evidence that an application deployment is healthy. After a staging deployment, validate the deployment in Datadog using the exact service and environment tags:

1. Search change-tracking events for `service:<service> env:<env>` over the deployment window. Confirm the deployment timestamp, cluster, namespace, new version, previous version when available, and `kube_condition_available:true`/`kube_condition_progressing:true`.
2. Query logs for the same service and environment immediately after rollout. Check both the broad service query and explicit failure statuses (`status:error`, 5xx) so an empty error query is not mistaken for proof that telemetry is functioning.
3. Query APM spans for post-deployment error spans and request volume/latency. Separate pre-deployment baseline from the short post-deployment window; do not call the rollout fully healthy when only a minute of traffic is available.
4. Check desired, available, ready, and unavailable Kubernetes replica metrics when those metrics are reporting. If metric queries return no data, report that limitation and rely only on the deployment event conditions and available telemetry; never infer replica health from an empty result.
5. State the confidence level explicitly: rollout confirmed, immediate errors absent, or runtime validation incomplete due to insufficient traffic/telemetry. Recheck after 10–15 minutes of normal staging traffic when the initial window is too short.

Keep deployment evidence separate from runtime evidence. A deployment event marked available does not prove request success, and zero matching logs may mean either no errors or missing log ingestion. See `references/datadog-stg-rollout-verification.md` for the reusable evidence checklist and Datadog query patterns.

## Safe Traffic Fixture Discovery for Stress Tests

When a user asks for a working production/staging payload or a stress-test fixture after deployment verification:

1. Search the application repository for maintained integration fixtures and identify the exact test function/file. Prefer synthetic or dedicated test-ad records over production replay.
2. Search Datadog APM separately by exact service and environment for successful `POST /predict` spans. Use APM only to confirm route, status, duration, image revision, pod phase, and environment; do not assume request bodies, image URLs, titles, or identifiers are retained.
3. Treat absence of staging `/predict` traffic as “no confirmed staging fixture,” not as proof of failure. Health probes such as `/metrics` only establish process/readiness health.
4. Do not reconstruct or paste a production payload from traces, logs, or source if it contains customer-like ad data or external image URLs. Return the fixture path and a redacted schema instead.
5. For stress testing, require an approved dedicated staging test-ad fixture and an explicit target endpoint/rate/stop condition. Never replay production traffic or run a load test against production by default.

Use `references/datadog-payload-discovery.md` for the Datadog query/evidence pattern and safe reporting template.

## Evidence Discipline

- Start with the exact Helm/Kubernetes error and preserve the failing field and rendered value.
- Treat user-provided CI output as operational evidence; label inferred source paths as hypotheses until repository inspection confirms them.
- Do not record credentials, tokens, secret payloads, or full authenticated URLs.
- Distinguish informational warnings, such as optional missing values files, from the fatal API validation error.
- Record whether `--atomic` rolled back the release. Never claim a deployment succeeded without rollout evidence.
- For a live staging check, report repository/configuration evidence separately from cluster evidence. A known namespace, release name, or Helmfile target is not proof that the workload was deployed.

## Live Staging Verification

Use this section when the request is to check an already-deployed staging workload rather than diagnose a Helm render error:

1. Discover the target from the deployment repository: environment, AWS region, Kubernetes context, namespace, release/deployment name, selector, and expected image/tag variables. Read the actual environment overlay and Helmfile; do not infer names from the application repository alone.
2. Inspect the active Kubernetes context and authentication method before querying. Prefer an explicit `--context <staging-context>` on every read-only command so a production context is never accidentally used or changed.
3. Validate cloud credentials with a redacted identity check and refresh them using the configured organization mechanism (SSO, credential process, role helper, or user-provided profile). Do not attempt to repair static credential files by guessing values. Never print tokens or credential-file contents.
4. Only after authentication succeeds, collect read-only evidence in one pass: deployment/statefulset summary, rollout status, pods with node/readiness state, recent namespace events, and recent container logs. Also read back the deployed image digest/tag and revision annotations when available.
5. If authentication fails, stop the Kubernetes investigation and state exactly that rollout/pod/event/log evidence is unavailable. Do not report the deployment as healthy or unhealthy based on source state, CI/MR state, or an empty command result.
6. After Kubernetes evidence is available, perform the Datadog post-deployment checks in this skill. Keep “rollout confirmed” distinct from “runtime healthy”; lack of logs can mean lack of traffic or missing ingestion.

The completion standard for a staging check is an evidence table covering target, rollout, replicas, image revision, events, logs, and Datadog telemetry, or an explicit blocker for each unavailable item.

## Repository Ownership Model

Classify every repository in the flow:

1. Trigger/pipeline repository: forwards variables or starts a downstream deployment; change it only if it formats or mutates the bad value.
2. Deployment orchestrator repository: owns generated Helmfiles, environment overlays, values composition, and application selection; this is usually the primary fix location.
3. Shared chart repository: owns generic manifest templates; apply defense-in-depth validation/quoting here when the chart accepts unsafe generic values.
4. Application repository: change only when it owns the values or manifest that creates the invalid field. Do not modify application code for a manifest-validation failure.

Confirm ownership by reading the trigger variables, downstream project/path, generated Helmfile or values templates, and the chart template that emits the failing field.

## Procedure

1. Capture the failure boundary. Record release, namespace, chart, command flags, failing Kubernetes object/field, exact value, and rollback behavior. Completion criterion: the fatal error is separated from nonfatal warnings.
2. Normalize the rendered value. Check whether it is numeric, scientific notation, YAML-coerced, truncated, or otherwise transformed. For numeric-looking values, compute or verify the plain representation with a tool rather than mental arithmetic. Completion criterion: the relationship between the invalid and source representation is explicit.
3. Map the pipeline. Inspect CI trigger jobs for variables such as pipeline ID, commit SHA, image tag, environment, and application name. Follow downstream project/path variables. Completion criterion: every hop from source variable to deployment project is identified or explicitly marked unavailable.
4. Trace values and templates. Search environment overlays, generated Helmfiles, values templates, and chart helpers/templates for the source variable and target field. Completion criterion: the template that emits the invalid Kubernetes field is read directly.
5. Assign ownership. Put the primary fix where the unsafe value is introduced or incorrectly typed. Consider chart-level normalization as defense in depth, not as evidence that the chart is the primary owner. Completion criterion: the answer names primary, secondary, and no-change repositories with reasons.
6. Design a Kubernetes-safe fix. Quote values at insertion time, sanitize label values, or move rollout-only data to an annotation/checksum. Preserve selectors and label consistency. Completion criterion: an expected rendered YAML example is provided.
7. Verify without production side effects. Prefer `helm lint` and `helm template` against the generated values, then inspect the rendered object with a YAML parser or targeted text check. Retain `--wait`, timeout, and `--atomic` for a later authorized retry. Completion criterion: output contains neither the unsafe representation nor an unquoted numeric label.
8. Document the finding. Update the requested vault ticket with the exact failure, root cause, repository ownership, proposed fix, workaround, risks, and unchecked validation steps. Read the changed note back and confirm no sensitive material was added.

## Kubernetes Label Rules

Pod-template labels must be strings accepted by Kubernetes label-value syntax. Scientific notation such as `5.9864096e+07` is invalid even when it represents an otherwise valid integer. Prefer descriptive, stable strings such as `pipeline-59864096` or a commit SHA. If metadata exists only to force a rollout, use a pod-template annotation or deterministic checksum instead of a label.

## Pitfalls

- Fixing the application repository when the manifest is generated elsewhere.
- Changing only the trigger that forwards a variable when the downstream orchestrator performs the unsafe YAML rendering.
- Assuming `toYaml` makes arbitrary label values safe; it serializes the value but does not guarantee Kubernetes label validity.
- Treating a skipped optional secrets file as the fatal cause when Helm proceeded to the API request.
- Retrying an unchanged `--atomic` deployment and producing the same failure.
- Recommending a quoted value without checking the final rendered manifest; quoting must survive every values/template boundary.
- Calling a chart hardening change the primary fix without tracing where the bad value originated.

## Verification

- [ ] Exact fatal API error and rendered value recorded.
- [ ] Nonfatal warnings separated from the root cause.
- [ ] Source variable and repository handoffs traced.
- [ ] Primary owner and optional defense-in-depth owner identified.
- [ ] Helm values render with a quoted, Kubernetes-safe string.
- [ ] Rendered Deployment/Pod template passes label validation checks.
- [ ] No production retry or patch reported unless independently verified.
- [ ] Vault documentation read back and secrets redacted.

## Supporting Reference

See `references/pipeline-id-label-incident.md` for the reusable evidence pattern from a production deployment where a pipeline ID became scientific notation in a pod-template label.
