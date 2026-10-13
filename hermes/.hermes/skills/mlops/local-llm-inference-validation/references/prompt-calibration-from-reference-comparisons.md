# Prompt calibration from reference comparisons

Use this reference when a local model must match an existing classification corpus.

## Evidence from the Phi-4 Play Store probe

A 10-row real Phi-4 comparison separated sentiment agreement (8/10) from category agreement (4/10). The local model produced category aliases and labels outside the declared vocabulary, including `Too many ads`, `UI/UX`, and `App Errors / Crashes`, while the prompt simultaneously claimed that the category list was strict. It also returned `neutral` for short positive Indonesian reviews despite a closed positive/negative instruction.

## Calibration method

1. Inspect reference labels before editing the prompt; do not infer taxonomy from model outputs.
2. Make one canonical category vocabulary and remove every few-shot example containing an out-of-vocabulary label.
3. Add an explicit invalid-label rule and exact alias mappings, such as `Too many ads` -> `Excessive/Annoying Ads`, `App Errors / Crashes` -> `Application Errors / Crashes`, and `UI/UX` -> `Others` when no more specific supported category applies.
4. Replace broad instructions such as `identify ALL potentially relevant categories` with `assign the smallest sufficient set supported by explicit evidence`.
5. Add boundary examples for short praise, accessibility complaints, ad volume, auto-redirects, paid listings, low views, update complaints, and rejected ads.
6. Add a final self-check requiring closed-set sentiment, exact category strings, no invented labels, and one result per input index.
7. Enforce the contract in code after generation: normalize known aliases and reject or route unknown labels to the agreed fallback. Prompt-only compliance is not sufficient for exact-match reporting.
8. Re-run the same fixed sample after each change; a small sample diagnoses failure modes but does not establish overall quality.

The original session's full comparison artifact is in the vault, not this skill reference. Do not treat the 10-row sample as a general accuracy estimate.
