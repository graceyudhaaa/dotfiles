---
name: media-rendering-engineering
description: "Use for media transform and transition renders."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [media, video, rendering, moviepy, ffmpeg, deterministic, testing]
---

# Media Rendering Engineering

## Purpose

Build reusable, deterministic media-rendering helpers whose behavior is covered by tests and whose actual encoded output is inspected. Use this for image/video transforms, animation graphs, transitions, easing, compositing, and renderer replacement evaluations.

## When to Use

Use when a task involves one or more of:

- Animated horizontal or vertical movement, zoom, pan, crop, or opacity.
- Easing functions or keyframe interpolation.
- Crossfades, masks, compositing, or transition timing.
- MoviePy, Pillow, NumPy, FFmpeg, PyAV, or another optional media stack.
- Replacing or comparing a renderer while preserving behavior.
- Diagnosing visual artifacts such as jitter, shimmer, borders, or frame discontinuities.

## Workflow

1. Inspect the existing renderer, utility conventions, dependency boundaries, fixtures, and output contract before editing.
2. Define a small reusable API around pure concepts: easing, keyframe validation, interpolation, transform state, composition, and rendering.
3. Write focused tests before implementation. Cover clamping, monotonic keyframe times, mismatched series, duration constraints, and the visible magnitude of the intended motion.
4. Keep optional media imports lazy. Pure utility imports must not require MoviePy, Pillow, NumPy, or FFmpeg when those dependencies are not installed in the production path.
5. Use deterministic fixtures and explicit timing. For demonstrations, use short keyframe intervals and strong but valid values so each effect is observable without making the clip unnecessarily long.
6. Render on a stable high-resolution working canvas when transforms involve zoom and pan. Apply continuous/subpixel positioning, stable resampling, compositing and transitions at working resolution, then downsample once with a high-quality filter.
7. Validate the real artifact, not only the Python object: assert output existence and inspect FFmpeg metadata for codec, dimensions, frame rate, frame count, and duration tolerance.
8. Inspect representative frames or a contact sheet. Check motion continuity, transition timing, borders, cropping, resampling artifacts, and whether both source assets appear as intended.
9. Run focused tests, then the relevant broader suite. Run Ruff and ty separately when available, reporting static-analysis results independently from tests and visual checks.
10. Keep production dependency, deployment, and rollout changes isolated until the candidate has passed evaluation against the real golden fixtures.

## API Design Guidance

- Represent keyframes as validated immutable data with explicit time and value series.
- Clamp timestamps outside the timeline to endpoint values.
- Apply easing inside each keyframe segment, not to the entire timeline accidentally.
- Keep spatial transforms independent from opacity/crossfade logic so each behavior can be tested and composed separately.
- Prefer normalized image-center coordinates for portable pan definitions, then clamp them to the valid crop region after zoom is applied.
- Provide a direct render helper in addition to notebook/demo wiring when users ask for a clip; the notebook should exercise the reusable implementation rather than duplicate it.
- Accept custom easing as a typed callable `(progress: float) -> float` on every public builder/render entry point, not only on the lowest-level interpolation helper. Clamp the returned progress before applying it to keyframe values.
- Treat transform easing and transition-opacity easing as separate concerns: passing a custom easing into a spatial transform clip does not automatically change a stock `CrossFadeIn`. If the transition itself must use the curve, implement and test an eased opacity mask or equivalent transition primitive.

## Jitter and Artifact Pitfalls

- Per-frame integer crop rounding can cause visible stepping during slow movement.
- Independently changing integer resize dimensions can change the resampling grid and create shimmer.
- Applying a crossfade does not normally cause geometric jitter, but it can make existing instability easier to see.
- Smoothstep and cubic easing are continuous and are not, by themselves, evidence of random motion.
- A metadata-valid video can still be visually wrong; always inspect frames.
- A visually smooth demonstration does not establish pixel parity with a different renderer. Parity requires matching transform order, frame-time conventions, easing, rasterization, alpha behavior, fonts, preprocessing, audio synchronization, and encoding.

## Verification Checklist

- [ ] Focused tests fail for the expected reason before implementation.
- [ ] Pure behavior tests pass without optional media imports.
- [ ] Actual deterministic render completes under the target Python/runtime.
- [ ] FFmpeg metadata matches the declared output contract.
- [ ] Contact sheet or representative frames show the requested effects.
- [ ] No obvious borders, abrupt jumps, or resampling shimmer.
- [ ] Ruff and ty findings are reported separately from test results.
- [ ] Generated artifacts and temporary evaluation outputs are not accidentally committed.
- [ ] Production/deployment integration remains unchanged until golden-fixture evaluation is complete.

## References

- See `references/optional-dependency-video-pipeline.md` for the validated short-transform/crossfade recipe and jitter diagnosis from a representative MoviePy evaluation.
- See `references/custom-easing-public-api.md` for the callable easing contract, public API threading, RED-GREEN-REFACTOR tests, and transform-versus-transition-opacity distinction.
