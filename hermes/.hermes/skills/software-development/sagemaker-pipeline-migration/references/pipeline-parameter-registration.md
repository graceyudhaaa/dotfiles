# SageMaker Pipeline Parameter Registration

## Failure signature

SageMaker may reject `Pipeline.upsert()` with:

```text
ValidationException: Unknown property reference [Parameters.<Name>]
```

This means a step contains a pipeline-variable reference such as `Parameters.ModelArtifactS3Uri`, but the corresponding parameter is absent from the pipeline's top-level `Parameters` collection.

## Correct construction pattern

Create the parameter once, reuse the object in the step, and register that same object on the pipeline:

```python
artifact_uri = ParameterString(name="ModelArtifactS3Uri", default_value=default_uri)

export_step = ProcessingStep(
    ...,
    inputs=[ProcessingInput(source=artifact_uri, destination=input_dir)],
)

pipeline = Pipeline(
    name=pipeline_name,
    parameters=[artifact_uri],
    steps=[export_step],
)
```

Do not create the `ParameterString` inline only inside `ProcessingInput` and assume SageMaker will discover it.

## Offline SDK definition probe

Use the real SDK builder, but replace AWS boundaries:

1. Set `ENV` and a non-credential `AWS_DEFAULT_REGION` before importing the module.
2. Monkeypatch secret/config helpers to return fake role, subnet, and security-group values.
3. Replace local `ProcessingStep.code` and config paths with `s3://offline-bucket/...` placeholders. This prevents the SDK from attempting an S3 upload while compiling the definition.
4. Call `build_pipeline()` and parse `json.loads(pipeline.definition())`.
5. Assert that the top-level `Parameters` list contains the expected parameter name.
6. Assert the expected step is present.

Example shell probe shape (use placeholders only; never insert credentials):

```bash
AWS_EC2_METADATA_DISABLED=true \
AWS_DEFAULT_REGION=ap-southeast-1 \
ENV=stg \
python -c 'import json; import pipelines.retraining.pipeline as m; ...; p, _, _ = m.build_pipeline(); d = json.loads(p.definition()); assert any(x.get("Name") == "ModelArtifactS3Uri" for x in d["Parameters"])'
```

A probe that stops at missing local AWS region, credentials, or an attempted code upload has not tested the pipeline contract. Correct the probe's isolation boundary and rerun; do not interpret those setup failures as SageMaker validation results. Never call `upsert()` or `start()` during this verification.
