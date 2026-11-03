# Optional-Dependency Video Pipeline Reference

## Validated Recipe

For a reusable short MoviePy transform/crossfade example:

- Keep easing, keyframe validation, interpolation, transform state, and composition in a project utility module.
- Keep MoviePy, Pillow, NumPy, and FFmpeg imports lazy so the module can be imported by production paths without evaluation dependencies.
- Use two deterministic checked-in images and short scenes (1.5 seconds each by default) with a shorter overlap (0.45 seconds) so horizontal motion, vertical motion, zoom, pan, easing, and crossfade are easy to see.
- Use normalized image-center coordinates and zoom values above 1.0 to provide crop room without exposing borders.
- Render transforms at 4x output resolution with floating-point affine positioning, composite/crossfade there, and downsample once with Lanczos.

## Jitter Diagnosis

A direct per-frame implementation showed instability caused by two coupled rasterization choices:

1. The crop center was rounded to integer output pixels on every frame.
2. The resized image dimensions changed as independently rounded integers on every frame.

The resulting crop and resampling grids changed discontinuously even though the mathematical motion was smooth. Supersampling, continuous high-resolution positioning, stable resampling, and a single final downsample removed the obvious stepping/shimmer in the deterministic contact-sheet inspection.

Crossfade opacity and smoothstep easing were not the geometric cause; the transition can make an existing artifact easier to notice.

## Verification Pattern

Run focused unit tests for pure interpolation/keyframe behavior first. Then execute the notebook or direct render helper under the target Python environment. Validate the MP4 with FFmpeg metadata and inspect a contact sheet. Report these as separate evidence classes: unit tests, static analysis, encoded metadata, and visual inspection. A smooth demonstration is not proof of pixel parity with another renderer.