# Video Renderer Library Evaluation Reference

Use this reference when a media-producing service needs a library replacement and the evaluation host lacks sudo.

## Evaluation order

1. Trace the canonical source and deployment path before changing dependencies. For a submodule-based worker, identify the standalone source repository, the parent repository's pinned submodule commit, the worker Dockerfile, CI image name/tag, and Helm values.
2. Freeze a deterministic fixture from checked-in assets. Include the actual resolution/FPS, image and video layers, text/font rendering, transitions/easing, alpha or mask behavior, audio, and cleanup/cache behavior used in production.
3. Render the current implementation first. Capture dimensions, FPS, duration/frame count, audio stream, codec/pixel format, output bytes, wall time, peak memory, FFmpeg version/path, and selected frames.
4. Test candidate libraries behind a common renderer contract. Keep service integrations mocked and the fixture offline.
5. Compare metadata, representative frames, audio, performance, and failure/cleanup behavior. A playable MP4 alone is not parity.
6. Keep evaluation dependencies separate from production dependencies until a candidate passes gates.

## Candidate classes

- High-level direct replacement: evaluate first when the current system uses layered clips, timed composition, text, images/video, audio, and transforms. MoviePy 2.x is the natural Python candidate for this class.
- Low-level FFmpeg wrapper: use `ffmpeg-python` for fixed filter graphs, concat, overlays, fades, scaling, and muxing. It is usually a performance backend or targeted optimization, not a direct scene-graph replacement.
- Custom frame compositor: Pillow + NumPy + `imageio-ffmpeg` offers maximum control over per-frame pixels, easing, alpha, and text but creates more internal code to maintain.
- Low-level FFmpeg bindings: PyAV exposes containers/streams/packets/frames and may require a custom compositor. Check its Python requirement against the service runtime before considering it.
- Cross-runtime renderer: tools such as Remotion can be strategic options but introduce a new Node/browser runtime, image, CI, and worker contract; keep them out of a first Python replacement spike.

## No-sudo setup pattern

Use the existing `uv` executable and an isolated environment. Do not install into the system interpreter and do not require host apt/sudo.

```bash
uv venv --python 3.10 .venv-video-evaluation
uv pip install --python .venv-video-evaluation/bin/python \
  -r notebook/requirements-video-evaluation.txt
```

Resolve a user-space FFmpeg executable through `imageio-ffmpeg`:

```python
import os
import subprocess
from pathlib import Path
import imageio_ffmpeg

ffmpeg_exe = Path(imageio_ffmpeg.get_ffmpeg_exe())
os.environ["IMAGEIO_FFMPEG_EXE"] = str(ffmpeg_exe)
assert ffmpeg_exe.is_file()
print(subprocess.run([str(ffmpeg_exe), "-version"], check=True,
                     capture_output=True, text=True).stdout.splitlines()[0])
```

Keep this distinct from the Dockerfile: packages installed inside a Docker build do not imply that the developer needs sudo on the host. If the renderer depends on a system binary in production, verify it in the image build rather than asking for host installation.

## Observed candidate facts from the Autoads assessment

These are planning-time observations; re-check versions before implementation:

- Autoads currently pins `movis==0.7.1`, uses a custom `ModifiedComposition`, and renders through NumPy/imageio with FFmpeg-backed output.
- MoviePy PyPI metadata reported 2.2.1 and Python 3.9+ compatibility. Its high-level primitives cover video/image/audio/text clips, compositing, timing, transforms, and FFmpeg output. MoviePy 2 has breaking API changes from v1; use v2 syntax only.
- `ffmpeg-python` metadata reported 0.2.0 and provides Python construction of complex FFmpeg filter graphs; it does not supply a high-level scene graph.
- PyAV metadata reported 18.1.0 and Python >=3.11 compatibility, conflicting with the current Autoads Python 3.10 Docker runtime. Treat this as deferred unless the runtime is upgraded.
- The current worker contract includes Celery task `autoads.generate_video`, queue `autoads`, MP4 output, Dailymotion upload, Polaris success/error messages, and cache cleanup. Preserve these while swapping the renderer.

## Comparison checklist

For each renderer, record:

- canvas width/height and FPS;
- duration and frame count, including transition-boundary drift;
- audio presence, duration, codec, and synchronization;
- codec, pixel format, and FFmpeg version;
- output size, wall-clock time, and peak RSS;
- selected frames at 0%, 25%, 50%, 75%, and 100%;
- mean absolute pixel error and a perceptual score where available;
- missing assets, black frames, text/font differences, alpha/mask errors, and cleanup failures;
- whether the result fits the worker's current CPU/memory budget.

Classify evidence separately as:

- offline local render;
- static Docker/CI/Helm verification;
- staging execution;
- production execution.

Do not infer a later class from an earlier one.
