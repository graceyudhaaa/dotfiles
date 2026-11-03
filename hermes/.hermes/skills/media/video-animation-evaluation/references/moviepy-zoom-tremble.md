# MoviePy zoom-tremble reference

## External case

MoviePy issue #183, “Zoom effect trembling,” describes a slow zoom becoming shaky. The maintainer attributed the visible effect to low resolution and recommended rendering clips at 4× size before applying the zoom, then downsampling the final result. The reporter confirmed that the supersampled workflow removed noticeable trembling.

Source: https://github.com/Zulko/moviepy/issues/183

## Application to custom per-frame rendering

That historical issue is evidence for a related artifact class, not proof that every current MoviePy zoom problem has the same root cause. In a custom renderer, inspect these additional mechanisms:

- integer rounding of crop origins or positions;
- per-frame changes to integer resize dimensions;
- resampling-grid changes caused by resizing each frame independently;
- insufficient working resolution for subpixel motion;
- frame-time or FPS mismatches.

A crossfade affects opacity and may make shimmer easier to notice, but it normally does not create geometric zoom jitter. Easing changes motion velocity; it should not add random spatial movement.

## Reproduction guidance

When diagnosing a notebook animation, compare:

1. normal-resolution rendering;
2. 2× or 4× working-resolution rendering followed by one final downsample;
3. integer crop versus subpixel affine transform;
4. zoom-only, pan-only, and zoom-plus-pan variants;
5. crossfade disabled versus enabled.

Record source dimensions, output dimensions, FPS, frame count, transform order, crop policy, and resampling method with each result.
