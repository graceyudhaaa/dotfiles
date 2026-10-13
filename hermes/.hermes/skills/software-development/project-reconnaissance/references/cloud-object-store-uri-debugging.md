# Cloud object-store URI debugging

Use this when a SageMaker/AWS-backed job reports an invalid S3 key, especially an illegal `//` subsequence.

## Evidence sequence

1. Preserve the exact failing URI; do not normalize it before recording it.
2. Search the repository for the error text, distinctive path fragment, resource name, and URI builders. Identify whether the repository owns the failing join.
3. Inspect the resource read-only. For a SageMaker Feature Group:

```bash
aws sagemaker describe-feature-group \
  --feature-group-name <name> \
  --region <region> \
  --query 'OfflineStoreConfig.S3StorageConfig' \
  --output json
```

4. Compare `S3Uri` and `ResolvedOutputS3Uri`. A trailing slash in `S3Uri` is valid provider configuration; a `ResolvedOutputS3Uri` with a single separator proves the provider's resolved path is not itself malformed.
5. Trace the failing consumer and resource lifecycle, not just the URI join. Check whether the ingestion path calls `FeatureGroup.create()` on every run and only catches `ResourceInUse` afterward. For Iceberg Feature Groups, duplicate creation may pre-allocate offline-store paths before rejection; if a trailing-slash prefix is combined with that generated path, the resulting key can contain `//`. Compare specialized ingestion methods (for example, KMS-enabled paths) with the normal path: they may bypass an existing-resource guard already used elsewhere. Reuse a read-only `describe()`/existence check and call create only when absent; handle the create race separately.

6. When creating a Feature Group, normalize the configured prefix at the create boundary. For a base/suffix join, normalize both sides:

```python
uri = f"{base_uri.rstrip('/')}/{suffix.lstrip('/')}"
```

For a base URI passed directly as the Feature Group S3 prefix, remove trailing separators with `base_uri.rstrip('/')` only in the creation call. Keep the configured value unchanged elsewhere unless its contract requires normalization.

7. Add an offline regression test with a fake Feature Group: an existing group must not receive another `create()` call; a missing group must be created with a normalized S3 prefix. Test the actual specialized ingestion path, not only a shared helper or the normal non-KMS path.

8. Check the declared lockfile and actual runtime package versions independently. A local import check does not prove the container/image runtime.

## Interpretation

- `S3Uri` and resolved URI both contain `//`: investigate provider configuration or resource creation.
- Resolved URI is clean but the downloader error contains `//`: investigate downloader/library joining.
- Repository has no matching downloader or join: do not invent a source patch; identify the external owner and provide the exact evidence.

Keep read-only AWS inspection separate from upsert/start/recreate actions. A code change that normalizes the prefix affects new Feature Groups only; it does not rewrite an existing resource's stored S3 configuration. Before claiming the existing pipeline is fixed, inspect its current `S3Uri` and `ResolvedOutputS3Uri` after credentials are available. If its resolved URI is still malformed, determine whether the consumer can be fixed or whether an approved resource replacement is necessary. Do not recommend recreating a Feature Group unless the state-changing workaround is explicitly approved.