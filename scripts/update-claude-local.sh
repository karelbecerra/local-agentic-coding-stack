#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$(realpath "$0")")"

SOURCE_SCRIPT="$PWD/claude-local.sh"
TARGET_DIR="$HOME/.local/bin"
TARGET_BIN="$TARGET_DIR/claude-local"

# 1. Write the updated claude-local.sh configured directly for llama-server (Qwen4)
cat << 'EOF' > "$SOURCE_SCRIPT"
#!/usr/bin/env bash

set -euo pipefail

# Point directly to llama-server on port 8000 (change to http://127.0.0.1:8000 if calling from another LAN machine)
export ANTHROPIC_BASE_URL="http://127.0.0.1:8000"
export ANTHROPIC_AUTH_TOKEN="sk-somefakekey"
MODEL="qwen4"

export ANTHROPIC_MODEL="$MODEL"
export ANTHROPIC_DEFAULT_SONNET_MODEL="$MODEL"
export ANTHROPIC_DEFAULT_OPUS_MODEL="$MODEL"
export ANTHROPIC_DEFAULT_HAIKU_MODEL="$MODEL"
export CLAUDE_CODE_SUBAGENT_MODEL="$MODEL"

export CLAUDE_CODE_MAX_OUTPUT_TOKENS=32768
export MAX_THINKING_TOKENS=16384
export CLAUDE_CODE_MAX_CONTEXT_TOKENS=131072
export CLAUDE_CODE_AUTO_COMPACT_WINDOW=114688

export API_TIMEOUT_MS=900000
export CLAUDE_CODE_DISABLE_EXPERIMENTAL_BETAS=1
export CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1
export CLAUDE_CODE_ATTRIBUTION_HEADER=0

unset ANTHROPIC_API_KEY

exec claude --model "$MODEL" "$@"
EOF

# 2. Ensure ~/.local/bin exists, install the binary, and set permissions
mkdir -p "$TARGET_DIR"
chmod +x "$SOURCE_SCRIPT"
cp "$SOURCE_SCRIPT" "$TARGET_BIN"
chmod +x "$TARGET_BIN"

echo "Updated $SOURCE_SCRIPT and installed to $TARGET_BIN"

# 3. Verify PATH resolution
if [[ ":$PATH:" != *":$TARGET_DIR:"* ]]; then
    echo "Warning: $TARGET_DIR is not in your PATH."
    echo "Add this to your ~/.bashrc or ~/.zshrc: export PATH=\"\$HOME/.local/bin:\$PATH\""
else
    echo "Verified: $(command -v claude-local)"
fi