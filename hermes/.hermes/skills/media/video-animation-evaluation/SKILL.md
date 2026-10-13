---
name: video-animation-evaluation
description: "Use when rendering or evaluating video. Check duration."
version: 1.0.0
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [video, animation, moviepy, compositing, evaluation, reproducibility]
    category: media
---

# Video Animation Evaluation

Use this skill when building or comparing video-rendering candidates, especially when an animation must reproduce an existing compositor's timing and visual behavior. Prefer a renderer-neutral animation graph and verify the encoded artifact rather than trusting a successful API call.

## Core workflow

1. Define the output contract before rendering:
   - fixed duration, FPS, frame size, pixel format, and codec settings;
   - explicit frame-time convention (`frame_index / fps` or another documented convention);
   - interpolation, easing, extrapolation, and transform-order rules;
   - audio and alpha behavior.
2. Represent animation as a time-evaluated graph. At time `t`, return all dependent properties together, such as position, scale, crop, rotation, and opacity. Keep this evaluator independent of MoviePy or another backend.
3. Implement a deterministic backend adapter:
   - MoviePy `Clip.transform` is appropriate for arbitrary per-frame graph evaluation;
   - `with_position(lambda t: ...)` is useful for position-only animation;
   - use a transformed mask or `CrossFadeIn`/equivalent for opacity transitions;
   - use `ImageClip.with_duration`, `CompositeVideoClip`, and explicit encoding options.
4. For image zoom/pan, prefer a high-resolution working canvas and one final downsample. Use subpixel-capable affine transforms or high-resolution crop coordinates instead of repeatedly resizing to rounded output dimensions and cropping at integer positions.
5. Make crossfades explicit: overlap clips by the transition duration, apply opacity to the incoming clip, and set the composite duration to the sum of scene durations minus overlap.
6. Execute the notebook or script under the target Python environment. Validate both the notebook structure and the generated media.
7. Inspect the output with FFmpeg/ffprobe and assert codec, dimensions, frame rate, frame count, duration tolerance, and expected audio/alpha streams. A valid MP4 is not evidence of visual equivalence.
8. Compare representative frames, especially at animation start, middle, end, and transition midpoint. When parity matters, record frame metrics, difference images, encoder versions, source asset hashes, and all transform settings.

## Rendering full-length scenes

Do not assume a benchmark's short default duration represents the complete composition. Determine the intended end time from the composition timeline or its authoritative audio track, then request at least that duration; the renderer may clamp the output to the scene's actual duration. If a benchmark has a duration cap, pass a value that covers the full timeline rather than changing the scene's intrinsic timing.

For container runs, build the image from the checkout being tested, mount a test harness read-only if production images omit tests, override the application entrypoint to run the renderer directly, and bind-mount an output directory. Avoid starting workers or external integrations for an offline synthetic render. A synthetic fixture validates the renderer and long-duration encoding, not real asset loading or production content correctness.

See `references/full-scene-docker-render.md` for a reproducible container recipe and the verified Autoads full-scene example.

## Diagnosing shaky zooms and pans

Treat visible trembling as a rasterization/quantization symptom before blaming the easing function:

- Integer `round()` on crop coordinates turns continuous motion into one-pixel steps.
- Re-resizing the source independently on every frame changes the resampling grid and can produce shimmer.
- Low-resolution sources or insufficient oversampling make both effects more visible.
- A crossfade can expose or emphasize an artifact, but normally does not cause geometric zoom jitter.
- Smoothstep or cubic easing changes velocity; it should not introduce random spatial motion.

Use this diagnosis sequence:

1. Check the source dimensions against the output dimensions.
2. Inspect whether per-frame code rounds scaled dimensions, crop origins, or positions.
3. Render a high-resolution working version and downsample once.
4. Replace integer crops with a subpixel affine transform where possible.
5. Compare the same animation with pan disabled, zoom disabled, and crossfade disabled to isolate the mechanism.
6. Verify frame-time sampling and output FPS before changing easing parameters.

## Notebook implementation pattern

A reproducible MoviePy example should contain separate cells for:

- imports, paths, versions, and FFmpeg discovery;
- easing and graph helpers;
- a backend-specific animated clip constructor;
- scene construction and crossfade composition;
- encoding;
- media metadata and duration-tolerance assertions;
- notes describing known fidelity differences.

Use checked-in deterministic assets when evaluating a renderer. Do not treat a synthetic probe as proof of parity with a production compositor.

## Pitfalls

- Do not describe MoviePy as having a native Movis-style graph editor. The graph evaluator is application code; MoviePy supplies frame/timeline hooks.
- Do not assume a successful render proves correct easing, crop order, alpha handling, or pixel parity.
- Do not compare encoded bytes when the acceptance criterion is visual equivalence; separate byte, metadata, frame, perceptual, and audio comparisons.
- Do not use exact decimal duration assertions when the requested duration is not an integer number of frames. Allow the documented one-frame timestamp tolerance and assert frame count/FPS as well.
- Do not hide renderer-specific behavior inside the shared graph evaluator.

## Reference

See `references/moviepy-zoom-tremble.md` for the externally reported zoom-tremble case and the validated interpretation for custom per-frame MoviePy rendering.
