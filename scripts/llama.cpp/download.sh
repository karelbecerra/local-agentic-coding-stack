#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$(realpath "$0")")"
TARGET_DIR="$PWD/models/Qwen4-35B-A3B-GGUF"

mkdir -p "$TARGET_DIR"

# Install/upgrade huggingface_hub CLI if missing
# if ! command -v hf >/dev/null 2>&1; then
#     pip install -U "huggingface_hub[cli]"
# fi

# Download UD-IQ4_XS shards and BF16 vision projector
hf download unsloth/Qwen4-35B-A3B-GGUF \
    --include "UD-IQ4_XS/*" "mmproj-BF16.gguf" \
    --local-dir "$TARGET_DIR"

echo "Download complete in: $TARGET_DIR"

