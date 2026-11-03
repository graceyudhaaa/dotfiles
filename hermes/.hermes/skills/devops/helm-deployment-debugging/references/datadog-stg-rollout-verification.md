# Datadog STG rollout verification

Use this reference after a staging deployment has completed. Replace service and environment values; do not include credentials or secret payloads.

## Evidence sequence

1. Deployment/change events

   Search Datadog events for:

   ```text
   service:<service> env:<env> source:change_tracking
   ```

   Record the newest deployment event, timestamp, cluster, namespace, replica set, availability/progressing conditions, and APM version transition.

2. Immediate logs

   Query the post-deployment window:

   ```text
   service:<service> env:<env>
   service:<service> env:<env> (status:error OR status:500 OR status:502 OR status:503 OR status:504)
   ```

   An empty result is only evidence that no matching records were returned. Confirm whether the broad query is also empty before describing this as zero errors.

3. APM spans

   Compare a pre-deployment baseline with the post-deployment window using the same service/environment filter. Check request volume, latency, and error spans. Convert units using the tool metadata rather than assuming the duration unit.

4. Kubernetes metrics

   When available, query the deployment's desired, available, ready, and unavailable replica metrics scoped by deployment and namespace. No metric data is a telemetry gap, not proof of zero replicas or a healthy rollout.

## Reporting template

- Rollout: confirmed/not confirmed, timestamp, version, cluster, namespace.
- Immediate runtime signal: error logs and error spans in the post-deployment window.
- Capacity/readiness: desired vs available/ready/unavailable replicas, or explicitly unavailable.
- Confidence: complete, preliminary, or incomplete; explain the missing traffic or telemetry.
- Next check: repeat after 10–15 minutes of normal STG traffic if the post-deployment sample is short.

Never claim a deployment is fully healthy from a deployment event alone. Keep the Datadog links for the event/logs/traces in the evidence record where available.