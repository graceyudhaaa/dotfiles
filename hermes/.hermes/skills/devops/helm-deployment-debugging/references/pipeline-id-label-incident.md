# Pipeline-ID Label Incident Reference

## Evidence pattern

Observed production command:

```text
helmfile --file apps/$TRIGGER_APPNAME/helmfile.yaml sync
```

Affected object:

```text
Deployment/pricing in namespace datascience
```

Fatal API validation:

```text
spec.template.labels: Invalid value: "5.9864096e+07"
```

The value is scientific notation for pipeline ID `59864096`. Kubernetes label values cannot contain the scientific-notation `e` form.

## Trace pattern

- `shared-stages/helm/trigger.yml` forwards `PIPELINE_ID: ${CI_PIPELINE_ID}` and triggers the deployment project configured by `DEPLOYLAB_PATH`.
- The deployment orchestrator owns generated Helmfiles and values overlays for the standard (`CUSTOM_HELMFILE: "false"`) path.
- The generic chart's `charts/generic/templates/_labels.tpl` serializes `.Values.labels` with `toYaml`.
- The generic chart's Deployment template inserts those labels under both object metadata and `spec.template.metadata.labels`.

## Ownership conclusion

Apply the primary fix where the deployment orchestrator inserts or types the pipeline-derived label: render it as a quoted safe string, preferably `pipeline-<id>`. The shared chart can receive defense-in-depth normalization, but that does not replace tracing and fixing the source value. The application repository is not the owner when the failure occurs during Kubernetes manifest validation.

## Safe expected output

```yaml
labels:
  tag_version: "pipeline-59864096"
```

Do not accept these rendered forms:

```yaml
# Numeric YAML value; may be coerced downstream.
tag_version: 59864096

# Invalid Kubernetes label value.
tag_version: 5.9864096e+07
```

## Production safety

The original command used `--wait`, a bounded timeout, and `--atomic`; Helm rolled the failed upgrade back. Do not retry until the generated values and rendered Deployment have been inspected. Keep production retry and health verification as separate, explicitly authorized steps. Never copy masked CI credentials or secret values into documentation.
