# Standalone retraining notebook contract

## Allowed-input exception

“Do not reuse anything” normally means no existing retraining helpers or generated artifacts. If the user later supplies exact artifact URIs, treat only those URIs as allowed inputs. For example:

```python
ALL_ADS_TEXT_URI = "s3://gandalf-stg/retraining/users_data/all_ads_text.parquet"
EMBEDDINGS_URI = "s3://gandalf-stg/retraining/ads_embedding/embeddings.npy"
KEYS_URI = "s3://gandalf-stg/retraining/ads_embedding/keys.npy"
```

Download them read-only into a local input directory. Do not generate replacement `all_ads_text`, call Bedrock, load a manifest, or search another prefix.

## Static independence test

A notebook contract test should inspect only code-cell source and assert:

- exact requested chunk URIs and allowed artifact URIs are present;
- the ordered split is explicit (`[:5]`, `[5:6]`, `[6:7]` for seven chunks);
- notebook-local stage functions exist;
- imports/calls to the old retraining helpers, notebooks, exporters, and embedding generators are absent;
- upload, `upsert`, `start`, and trigger APIs are absent;
- download/training/export flags default false.

Run the test RED before writing the notebook, then GREEN after the first complete notebook draft.

## Supplied-array validation

Validate before fitting or training:

```python
ads = pd.read_parquet(all_ads_text_path)
keys = np.load(keys_path, allow_pickle=False)
embeddings = np.load(embeddings_path, allow_pickle=False)
if embeddings.ndim != 2:
    raise ValueError("embeddings must be a matrix")
if embeddings.shape[0] != len(keys):
    raise ValueError("keys and embeddings row counts differ")
if embeddings.shape[1] != 256:
    raise ValueError("unexpected embedding width")
if not np.isfinite(embeddings).all():
    raise ValueError("embeddings contain non-finite values")
if len(set(map(str, keys))) != len(keys) or ads.empty:
    raise ValueError("keys must be unique and all_ads_text must be non-empty")
```

Keep the arrays read-only in the workflow. Fresh transformer fitting may use their lookup values, but must not overwrite them.

## Evidence boundaries

- AST parsing proves syntax only.
- A disabled dry execution proves imports, definitions, and safety guards only.
- Local fixture execution proves transformation/training/export control flow only.
- A live artifact requires real row counts, feature dimensions, train/validation/test metrics, ONNX Runtime loading, and exact final-file membership.
- S3 upload, SageMaker execution, registration, deployment, and endpoint inference are separate evidence layers.
