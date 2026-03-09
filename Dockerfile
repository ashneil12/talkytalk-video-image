FROM pytorch/pytorch:2.7.1-cuda12.8-cudnn9-runtime

LABEL org.opencontainers.image.title="TalkyTalk LongCat Video Runtime" \
      org.opencontainers.image.description="Public GHCR image for the TalkyTalk LongCat Avatar Vast worker runtime" \
      org.opencontainers.image.source="https://github.com/ashneil12/talkytalk-video-image"

ARG COMFYUI_REPO=https://github.com/comfyanonymous/ComfyUI.git
ARG COMFYUI_REF=master
ARG COMFYUI_BUNDLE_ROOT=/default-comfyui-bundle/ComfyUI
ARG WAN_WRAPPER_REPO=https://github.com/kijai/ComfyUI-WanVideoWrapper.git
ARG WAN_WRAPPER_BRANCH=longcat_avatar
ARG KJNODES_REPO=https://github.com/kijai/ComfyUI-KJNodes.git
ARG VHS_REPO=https://github.com/Kosinkadink/ComfyUI-VideoHelperSuite.git
ARG MELBAND_REPO=https://github.com/kijai/ComfyUI-MelBandRoFormer.git
ARG INCLUDE_MELBAND=0
ARG INSTALL_FLASH_ATTN=0

ENV PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PYTHONUNBUFFERED=1 \
    HF_HUB_DISABLE_TELEMETRY=1 \
    DO_NOT_TRACK=1

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
      ca-certificates \
      curl \
      ffmpeg \
      git \
      libgl1 \
      libglib2.0-0 \
      libsndfile1 && \
    rm -rf /var/lib/apt/lists/*

RUN git clone --depth 1 --branch "${COMFYUI_REF}" "${COMFYUI_REPO}" "${COMFYUI_BUNDLE_ROOT}"

RUN python3 - <<'PY'
from pathlib import Path

source = Path("/default-comfyui-bundle/ComfyUI/requirements.txt")
target = Path("/tmp/comfyui.requirements.filtered.txt")
skip = {
    "torch",
    "torchvision",
    "torchaudio",
    "comfyui-workflow-templates",
    "comfyui-embedded-docs",
}

with source.open("r", encoding="utf-8") as src, target.open("w", encoding="utf-8") as dst:
    for line in src:
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            dst.write(line)
            continue

        package = stripped
        for separator in ("==", ">=", "<=", "~=", "!=", ">", "<"):
            if separator in package:
                package = package.split(separator, 1)[0]
                break
        package = package.split("[", 1)[0].strip().lower()
        if package in skip:
            continue
        dst.write(line)
PY

RUN python3 -m pip install -q -r /tmp/comfyui.requirements.filtered.txt

RUN mkdir -p "${COMFYUI_BUNDLE_ROOT}/custom_nodes"

RUN git clone --depth 1 --branch "${WAN_WRAPPER_BRANCH}" "${WAN_WRAPPER_REPO}" "${COMFYUI_BUNDLE_ROOT}/custom_nodes/ComfyUI-WanVideoWrapper" && \
    python3 -m pip install -q -r "${COMFYUI_BUNDLE_ROOT}/custom_nodes/ComfyUI-WanVideoWrapper/requirements.txt"

RUN git clone --depth 1 "${KJNODES_REPO}" "${COMFYUI_BUNDLE_ROOT}/custom_nodes/ComfyUI-KJNodes" && \
    if [ -f "${COMFYUI_BUNDLE_ROOT}/custom_nodes/ComfyUI-KJNodes/requirements.txt" ]; then \
        python3 -m pip install -q -r "${COMFYUI_BUNDLE_ROOT}/custom_nodes/ComfyUI-KJNodes/requirements.txt"; \
    fi

RUN git clone --depth 1 "${VHS_REPO}" "${COMFYUI_BUNDLE_ROOT}/custom_nodes/ComfyUI-VideoHelperSuite" && \
    if [ -f "${COMFYUI_BUNDLE_ROOT}/custom_nodes/ComfyUI-VideoHelperSuite/requirements.txt" ]; then \
        python3 -m pip install -q -r "${COMFYUI_BUNDLE_ROOT}/custom_nodes/ComfyUI-VideoHelperSuite/requirements.txt"; \
    fi

RUN if [ "${INCLUDE_MELBAND}" = "1" ]; then \
        git clone --depth 1 "${MELBAND_REPO}" "${COMFYUI_BUNDLE_ROOT}/custom_nodes/ComfyUI-MelBandRoFormer" && \
        if [ -f "${COMFYUI_BUNDLE_ROOT}/custom_nodes/ComfyUI-MelBandRoFormer/requirements.txt" ]; then \
            python3 -m pip install -q -r "${COMFYUI_BUNDLE_ROOT}/custom_nodes/ComfyUI-MelBandRoFormer/requirements.txt"; \
        fi; \
    fi

RUN if [ "${INSTALL_FLASH_ATTN}" = "1" ]; then \
        apt-get update && \
        apt-get install -y --no-install-recommends build-essential && \
        rm -rf /var/lib/apt/lists/* && \
        python3 -m pip install -q ninja packaging && \
        python3 -m pip install -q --no-build-isolation flash-attn; \
    fi

RUN python3 -m pip install -q soundfile && \
    python3 -c "import soundfile"

RUN wrapper_commit="$(git -C "${COMFYUI_BUNDLE_ROOT}/custom_nodes/ComfyUI-WanVideoWrapper" rev-parse HEAD)" && \
    kjnodes_commit="$(git -C "${COMFYUI_BUNDLE_ROOT}/custom_nodes/ComfyUI-KJNodes" rev-parse HEAD)" && \
    vhs_commit="$(git -C "${COMFYUI_BUNDLE_ROOT}/custom_nodes/ComfyUI-VideoHelperSuite" rev-parse HEAD)" && \
    comfyui_commit="$(git -C "${COMFYUI_BUNDLE_ROOT}" rev-parse HEAD)" && \
    melband_commit="" && \
    if [ "${INCLUDE_MELBAND}" = "1" ]; then \
        melband_commit="$(git -C "${COMFYUI_BUNDLE_ROOT}/custom_nodes/ComfyUI-MelBandRoFormer" rev-parse HEAD)"; \
    fi && \
    python3 - <<PY
import json
marker = {
    "image_type": "talkytalk-longcat-avatar",
    "base_image": "pytorch/pytorch:2.7.1-cuda12.8-cudnn9-runtime",
    "bundle_root": "${COMFYUI_BUNDLE_ROOT}",
    "comfyui_repo": "${COMFYUI_REPO}",
    "comfyui_ref": "${COMFYUI_REF}",
    "comfyui_commit": "${comfyui_commit}",
    "wan_wrapper_repo": "${WAN_WRAPPER_REPO}",
    "wan_wrapper_branch": "${WAN_WRAPPER_BRANCH}",
    "wan_wrapper_commit": "${wrapper_commit}",
    "kjnodes_repo": "${KJNODES_REPO}",
    "kjnodes_commit": "${kjnodes_commit}",
    "vhs_repo": "${VHS_REPO}",
    "vhs_commit": "${vhs_commit}",
    "include_melband": ${INCLUDE_MELBAND},
    "melband_repo": "${MELBAND_REPO}" if ${INCLUDE_MELBAND} else None,
    "melband_commit": "${melband_commit}" if ${INCLUDE_MELBAND} else None,
    "flash_attn": ${INSTALL_FLASH_ATTN},
}
with open("/etc/talkytalk-video-image.json", "w", encoding="utf-8") as marker_file:
    json.dump(marker, marker_file, sort_keys=True)
PY
