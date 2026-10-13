# ProcessingInput configuration mount contract

## Symptom

Dynaconf emits:

```text
toml_loader: /opt/ml/processing/input/config/settings.toml: [Errno 21] Is a directory
```

A later task may then report a missing key such as `aws.redshift_schema`. Treat the missing key as a possible secondary symptom: the TOML file may never have loaded.

## Correct contract

`ProcessingInput.destination` is a directory:

```text
source: config/settings.toml
destination: /opt/ml/processing/input/config
```

The runtime loader should read:

```text
/opt/ml/processing/input/config/settings.toml
```

For backward compatibility with a previously deployed file-looking destination, the old layout may be:

```text
/opt/ml/processing/input/config/settings.toml/settings.toml
```

The loader should select a regular file, not a directory, before invoking Dynaconf.

## Offline regression recipe

- Build a temporary directory containing `config/settings.toml/settings.toml`.
- Point the loader at the outer `settings.toml` directory.
- Assert that the nested file is selected and that an environment-specific key such as `aws.redshift_schema` loads.
- Build the pipeline with fakes and assert every ProcessingInput uses the directory destination.
- Import the concrete shared writer from its installed module path, e.g. `scarlet_mlops.utils.redshift`, without connecting to Redshift.
- Run focused tests and, if an independent check is requested, execute a new OS-safe `/tmp/hermes-verify-*` probe. Label that output as ad-hoc verification, not a canonical suite result.

Local success does not prove a running SageMaker pipeline has changed. The pipeline definition must be regenerated/upserted and the Processing job rerun before claiming deployed success.