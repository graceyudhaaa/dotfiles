# ONNX Runtime GenAI Artifact Verification

Use this reference when integrating a Hugging Face repository containing ONNX Runtime GenAI model variants.

## Artifact acquisition

1. Inspect the repository tree and choose the exact runtime variant (for example, CPU int4), rather than downloading the entire repository.
2. Download with `huggingface_hub.snapshot_download` and an explicit `allow_patterns` scoped to the selected subdirectory.
3. Keep the destination outside Git history; add the artifact root to `.gitignore`.
4. Validate the downloaded directory before use. Require `genai_config.json`, at least one `*.onnx` file, tokenizer/config files expected by the runtime, and preserve any matching `.onnx.data` external-data sidecars.

## Adapter seam

- Import `onnxruntime_genai` lazily so unit tests and pipeline-definition imports do not initialize a multi-gigabyte model.
- Inject the model directory and generation limits through configuration/environment variables.
- Use the documented API sequence: `Config`/`Model`, `Tokenizer`, `GeneratorParams.set_search_options`, `Generator.append_tokens`, repeated `generate_next_token`, then `get_sequence` and `Tokenizer.decode`.
- Unit-test the adapter with a fake runtime module; keep the real model check as a separate smoke test.

## Verification boundaries

Report these independently:

- **Structural validation:** required files and sidecars exist, configuration parses, and the artifact is ignored by Git.
- **Adapter tests:** fake-runtime behavior, lazy loading, prompt construction, and error handling.
- **Real inference smoke:** model initialization and generation complete for a tiny input. A successful download or structural validation does not prove generation works.

Large CPU-quantized models can still exceed available resident memory during runtime initialization. If a smoke process is killed by the OS, report the observed exit status and environment limitation; do not call it a successful inference result and do not silently replace it with a fabricated output.

## Review-fixture caution

When adding exported CSVs as fixtures, measure parseable rows with the project’s CSV reader rather than relying on line counts. Preserve source files byte-for-byte, record per-file row counts and schemas in tests, and check duplicate identity keys both within each export and across the combined snapshots.
