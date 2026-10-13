# Run-scoped SageMaker retraining continuation

Use this sequence for a retraining pipeline whose upstream extraction and embedding steps completed but a downstream refit/model step failed.

1. Identify the failed window's planned start and end from the manifest or execution metadata.
2. Build the exact key using the timezone-aware window values:

   `YYYYMMDDTHHMM+ZZZZ__YYYYMMDDTHHMM+ZZZZ`

   Example: `20260907T0000+0700__20260908T0000+0700`.
3. Build and publish the updated retraining image for the target environment.
4. Trigger the normal environment retraining job with `RETRAINING_RUN_KEY` set to that exact key. Do not select the extraction-resume job for a refit failure.
5. Confirm in logs that upstream steps restore validated checkpoints and that refit starts.

The retry is a new managed pipeline execution. It does not resume the original execution ID. It succeeds only when the checkpoint has the matching run key and step name and every referenced artifact is still readable and structurally valid.

For refit implementations, never size an accumulator only from the number of input rows when a row can expand into multiple values (for example, historical locations). Use an append-only disk-backed accumulator or a two-pass exact-size memmap. Add a regression test with one input row producing multiple expanded values.
