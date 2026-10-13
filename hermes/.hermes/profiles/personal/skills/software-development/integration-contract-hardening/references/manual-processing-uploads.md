# Manual Processing uploads with Scarlet S3Utils

Use this reference when a SageMaker Processing task must publish files through an application-owned object-store helper instead of SageMaker `ProcessingOutput` synchronization.

## Contract

1. Construct the storage utility only inside the runtime entrypoint or an injected factory. Importing and unit-testing the task must not create clients, read secrets, or make network calls.
2. Upload every intended file explicitly: partitioned chunks, aggregate tables, and manifests. Test the complete set with a fake uploader.
3. Do not declare the same local directory as a SageMaker `ProcessingOutput`; otherwise the files can be uploaded twice and the task has two competing ownership models.
4. Use deterministic recent and archive S3 prefixes. Downstream `ProcessingInput` and `TrainingInput` sources should use stable literal prefixes, not properties of outputs that no longer exist.
5. Derive the bucket from the configured `s3://` URI and pass the exact installed helper signature. Never log credentials, secrets, or connection strings.
6. Keep local filesystem writes for the task's staging area and manifest generation, then upload the finalized files after all writes complete.

## Offline test shape

Inject a fake with an `upload_file(local_path, bucket, destination)` method. Run the callable with a fixed clock and assert:

- recent and archival chunk destinations;
- aggregate and manifest destinations;
- bucket extraction from the configured URI;
- no uploader calls when no uploader is injected;
- downstream pipeline source strings point at the manually managed recent prefix;
- the user-data ProcessingStep has no `ProcessingOutput` declarations.

## Pitfalls

- Leaving old `ProcessingOutput` property references in downstream steps after removing outputs.
- Uploading only chunks while forgetting the manifest or aggregate table consumed by later tasks.
- Constructing `S3Utils` at module import time, which makes collection and local inspection cloud-dependent.
- Assuming a helper accepts an S3 URI when its installed signature expects a bucket and destination separately; inspect an existing in-repository call or the installed signature before changing it.
