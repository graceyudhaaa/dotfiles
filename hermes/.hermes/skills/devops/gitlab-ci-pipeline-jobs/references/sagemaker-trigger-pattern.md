# SageMaker-style GitLab CI trigger pattern

A repository may use a shared scheduler template rather than GitLab's native
`trigger:` keyword. The template installs dependencies, assumes the configured
AWS role, and invokes a Python module such as:

```yaml
script:
  - python -m pipelines.$FEATURE.$PIPELINE_MODULE
```

Feature jobs should provide explicit variables:

```yaml
variables:
  ENV: "stg"
  FEATURE: "seller_segmentation"
  PIPELINE_MODULE: "pipeline"
```

Recommended safety conventions:

- use a staging runner tag for `ENV=stg` and a production runner tag for
  `ENV=prd`;
- make cloud-affecting jobs manual;
- permit merge-request and develop-branch review paths according to the
  repository's existing policy;
- do not add credentials to the job because the shared template owns AWS
  authentication;
- validate YAML and inspect the invoked module before any real execution.

This is a reusable pattern, not proof that every repository uses the same
branch policy. Always inspect local CI conventions first.
