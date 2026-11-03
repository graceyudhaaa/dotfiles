# Rendering a full scene from a short benchmark

A benchmark often uses a deliberately short default duration to measure renderer startup and per-frame cost. That default is not necessarily the production composition duration.

## Workflow

1. Inspect the benchmark CLI and scene construction to learn whether a duration argument truncates the timeline.
2. Determine the intended end time from the composition duration or its authoritative soundtrack. Do not guess a representative duration or use a short benchmark default as the full output.
3. Request a duration at least as long as the timeline; let the composition determine the actual end if the renderer clamps the requested duration.
4. For Docker, build from the checkout under test. If the image omits test utilities, bind-mount only the harness read-only, override the normal service entrypoint, and bind-mount the output directory.
5. Verify the host-visible artifact with `ffprobe` (video/audio streams, codec, dimensions, FPS, frame count, and duration) and decode the entire file with `ffmpeg -v error -i OUTPUT.mp4 -f null -`.
6. Keep claims scoped: an offline synthetic fixture proves that the rendering path can complete, not that real external assets, payloads, or services work.

## Docker command pattern

Adapt paths, image tag, and paths inside the image to its Dockerfile:

```sh
docker run --rm \
  --mount type=bind,src="$PWD/test",dst=/app/test,readonly \
  --mount type=bind,src=/tmp,dst=/output \
  --entrypoint python IMAGE_TAG \
  /app/test/benchmark_video_render.py \
  --duration SCENE_DURATION_PLUS_MARGIN \
  --output /output/full-preview.mp4
```

The image must contain the production renderer and required assets. Mount the test tree only when it is absent from the image; do not overlay production code with the host tree unless explicitly testing host source inside the container.

## Verified Autoads example

In the Autoads checkout, the Movis benchmark defaulted to a 1-second preview while the production scene's soundtrack, `assets/scene/summertime.mp3`, was 30.093061 seconds. Building `autoads:current-preview` from the current worktree and running the benchmark in Docker with `--duration 31` produced `/tmp/autoads-docker-full-preview.mp4`.

The host-side `ffprobe` result reported H.264 video at 1024×768 and 30 fps, 902 frames over 30.066667 seconds, plus AAC audio of 30.06 seconds. The complete file decoded without FFmpeg errors. The benchmark reported 256.611 seconds render time and 1,014,096 output bytes.

This particular run used a synthetic 12-image fixture, fixture text, and bundled assets. It was a full-length renderer exercise, not a finished vehicle advertisement or a live Apollo/Adler integration test.