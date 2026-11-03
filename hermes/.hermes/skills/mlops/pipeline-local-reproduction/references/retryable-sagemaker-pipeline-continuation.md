# Retryable SageMaker pipeline continuation

## Contract

Keep the normal scheduled graph intact:

```text
GetUsersDataStep -> GenerateAdsEmbeddingStep -> RefitTransformersStep -> RetrainModelStep -> ExportOnnxModelsStep
```

Do not permanently publish a shortened graph for incident recovery. Use a stable run-window key, for example:

```text
2026-09-07T000000+0700__2026-09-08T000000+0700
```

Store immutable run-specific outputs and step checkpoints under a run prefix:

```text
retraining/runs/<run_key>/users_data/...
retraining/runs/<run_key>/artifacts/...
retraining/runs/<run_key>/checkpoints/get_users_data.json
retraining/runs/<run_key>/checkpoints/generate_ads_embedding.json
```

A checkpoint must include at least the run key, step name, `SUCCEEDED` status, and explicit output URIs. Treat it as a cache miss when the key mismatches, status is not successful, or any referenced object fails verification. Write it only after outputs are complete and validated, then read it back.

## Restore-or-execute behavior

For each expensive upstream Processing task:

1. Derive the run key from the intended data window.
2. Look up the task checkpoint for that key.
3. Verify every referenced manifest, parquet, array, or metadata object.
4. On a valid hit, restore the objects into the task's expected Processing output layout and exit successfully without Redshift/Bedrock work.
5. On a miss, execute the normal task, validate outputs, publish immutable run artifacts, then publish the success checkpoint.
6. Continue publishing stable recent/archive aliases only as downstream/audit conveniences.

`resume_from_archive` is a separate mechanism: it resumes an incomplete extraction's internal chunk sequence. It must not be treated as proof that a complete Processing step succeeded.

## Verification

Use offline tests with fake object stores and fake Redshift/Bedrock calls. Assert:

```text
first execution, run_key=A:  fetch -> embed -> refit fails
retry execution, run_key=A:  restore fetch -> restore embed -> refit runs
next execution, run_key=B:   fetch -> embed -> refit runs
```

Also assert that changing/upserting a later-stage fix does not remove upstream steps from the published graph or make a new run key reuse old artifacts. Validate output counts, manifest references, array dimensions, and checkpoint read-back before claiming continuation works. Do not call a static graph test or local fake-store test proof of a live SageMaker execution; report live STG/PRD validation separately and require readiness confirmation before it.
