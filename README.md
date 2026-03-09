# TalkyTalk Video Runtime Image

This image is intended to speed up cold starts for the LongCat Avatar video worker.

What it includes:
- a lean `pytorch/pytorch:2.7.1-cuda12.8-cudnn9-runtime` CUDA base
- a bundled ComfyUI checkout at `/default-comfyui-bundle/ComfyUI`
- preinstalled custom nodes used by TalkyTalk video jobs
- `ffmpeg`, `libsndfile`, `libGL`, and Python `soundfile`, which the LongCat Avatar audio path and node stack need at runtime
- an optional `flash-attn` build step

What it does not include:
- LongCat model weights
- VAE / text encoder / LoRA weights
- wav2vec / MelBand model files

Those assets should stay on the instance disk cache so the image remains smaller and faster to pull than the older `yanwk/comfyui-boot:cu128-megapak` path.

## Build

Software-only image, matching the current TalkyTalk runtime defaults:

```bash
docker build \
  -t ghcr.io/YOUR_ORG/talkytalk-video-runtime:longcat-avatar-v1 \
  .
```

Enable `flash-attn` at build time only if your build environment can compile it reliably:

```bash
docker build \
  --build-arg INSTALL_FLASH_ATTN=1 \
  -t ghcr.io/YOUR_ORG/talkytalk-video-runtime:longcat-avatar-fa2 \
  .
```

If you later need uploaded/noisy audio support and want MelBand preinstalled too:

```bash
docker build \
  --build-arg INCLUDE_MELBAND=1 \
  -t ghcr.io/YOUR_ORG/talkytalk-video-runtime:longcat-avatar-melband \
  .
```

## Runtime

Point TalkyTalk at the image with:

```bash
VASTAI_VIDEO_DOCKER_IMAGE=ghcr.io/YOUR_ORG/talkytalk-video-runtime:longcat-avatar-v1
```

The worker logs `/etc/talkytalk-video-image.json` at startup when this marker file exists, so you can confirm exactly which prebaked stack was used on a run.

If you do not want to publish a custom image yet, the current worker can also bootstrap itself from the public base image directly:

```bash
VASTAI_VIDEO_DOCKER_IMAGE=pytorch/pytorch:2.7.1-cuda12.8-cudnn9-runtime
```

That path is slower on the very first cold start because it clones ComfyUI and installs Python dependencies at runtime, but it avoids the 12 GB `yanwk` image pull and is much better for debugging and SSH access.

## GitHub Actions Build

The repo includes a workflow at [build-video-image.yml](/Users/ash/Documents/talkytalk-video-image/.github/workflows/build-video-image.yml) that builds and publishes the image to GHCR for `linux/amd64`.

What it does:

- supports manual dispatch with a custom image tag
- can optionally enable `flash-attn` or MelBand at build time
- publishes to `ghcr.io/<owner>/talkytalk-video-runtime`
- on `main`, also publishes `:longcat-avatar-latest`

Once the workflow succeeds, point TalkyTalk at the published image:

```bash
VASTAI_VIDEO_DOCKER_IMAGE=ghcr.io/YOUR_ORG/talkytalk-video-runtime:longcat-avatar-v1
```

If you are building from an Apple Silicon Mac locally, prefer the GitHub Actions workflow. The base image is `linux/amd64`, so local builds require an emulated pull of a very large PyTorch CUDA layer before the TalkyTalk layers even start building.

By default the app now excludes `CN` video hosts when searching Vast offers, because those hosts were the most likely to fail outbound Hugging Face downloads during model bootstrap. Override that with `VASTAI_VIDEO_EXCLUDE_GEOLOCATIONS` if you want a different filter or an empty value for no exclusions.

## Notes

- Keep this image software-only for now. Model files are better handled by the existing persistent-disk cache and warm-instance reuse.
- The runtime still applies the LongCat audio-padding hotfix on boot. That is deliberate, so workflow behavior stays consistent even if the upstream wrapper changes.
- This image is meant to reduce cold-start setup time while you continue tuning prompts, block swap, resolution, and other runtime settings.
