# Custom Easing Public API

Use a callable with normalized progress:

```python
def ease_out_quart(progress: float) -> float:
    progress = min(1.0, max(0.0, float(progress)))
    return 1.0 - (1.0 - progress) ** 4
```

Thread the callable through every public entry point:

```python
render_short_transform_crossfade_video(..., easing=ease_out_quart)
```

Implementation rules:

1. Keep interpolation pure and apply the easing independently inside each keyframe segment.
2. Clamp timestamps to endpoint values before invoking interpolation.
3. Clamp or validate the easing result to `[0.0, 1.0]` unless overshoot is an intentional, separately documented behavior.
4. Add endpoint, midpoint, clamping, and custom-interpolation tests. Follow RED-GREEN-REFACTOR and verify the expected import/API failure before implementation.
5. Run a real small render with the custom callback and inspect FFmpeg metadata; unit tests alone do not prove that the callback reaches the renderer.

Important distinction: a custom easing callback passed to transform clips controls pan/zoom timing only. A stock `CrossFadeIn` remains linear. For eased crossfade opacity, create a duration-aware opacity mask whose alpha is driven by the same callback and test the mask independently.

Validated example from the MoviePy evaluation:

- Python 3.13.
- `ease_in_out_sine(progress) = -(cos(pi * progress) - 1) / 2`.
- Small H.264 output rendered successfully at 320x240 and 24 FPS.
