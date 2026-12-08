
#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$(realpath "$0")")"

BASE_DIR="$PWD"
PID_FILE="$BASE_DIR/llama-server.pid"
LOG_FILE="$BASE_DIR/llama-server.log"

MODEL="qwen80B"
CONTEXT=128
PORT=8080
HOST="127.0.0.1"
THREADS=16

# Parse arguments
for arg in "$@"; do
    case "$arg" in
        model=*)   MODEL="${arg#*=}" ;;
        context=*) CONTEXT="${arg#*=}" ;;
        port=*)    PORT="${arg#*=}" ;;
        host=*)    HOST="${arg#*=}" ;;
        threads=*) THREADS="${arg#*=}" ;;
        *)
            echo "Unknown argument: $arg"
            exit 1
            ;;
    esac
done

# Validate context
case "$CONTEXT" in
    32|64|100|128|256) ;;
    *)
        echo "Invalid context. Use 32, 64, 100, 128 or 256."
        exit 1
        ;;
esac

CTX_SIZE=$((CONTEXT * 1024))

# Check existing server
if [[ -f "$PID_FILE" ]]; then
    PID=$(cat "$PID_FILE")

    if kill -0 "$PID" 2>/dev/null; then
        echo "Server already running (PID: $PID)"
        echo "Run ./stop.sh first."
        exit 1
    fi

    rm -f "$PID_FILE"
fi

EXTRA_ARGS=()

# Model configuration
case "$MODEL" in
    qwen4)
        MODEL_PATH="$BASE_DIR/models/Qwen4-35B-A3B-GGUF/UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf"
        MMPROJ_PATH="$BASE_DIR/models/Qwen4-35B-A3B-GGUF/mmproj-BF16.gguf"

        EXTRA_ARGS+=(
            --mmproj "$MMPROJ_PATH"
            --no-mmproj-offload
            --load-mode mmap
            --lazy-mode on
            -ot per_layer_token_embd=CPU
            --spec-type draft-mtp
            --spec-draft-n-max 2
            --reasoning-preserve
        )

        # Toggle thinking vs. fast non-thinking mode
        if [[ "${REASONING:-high}" == "off" ]]; then
            EXTRA_ARGS+=(
                --reasoning off
                --temp 0.7
                --top-p 0.8
                --top-k 20
                --min-p 0.0
                --presence-penalty 1.5
            )
        else
            EXTRA_ARGS+=(
                --reasoning on
                --chat-template-kwargs "{\"reasoning_effort\":\"${REASONING:-high}\"}"
                --temp 1.0
                --top-p 0.95
                --top-k 20
                --min-p 0.0
            )
        fi

        case "$CONTEXT" in
            32|64)
                EXTRA_ARGS+=(-ctk f16 -ctv f16)
                ;;
            100|128)
                EXTRA_ARGS+=(-ctk q8_0 -ctv q8_0)
                ;;
            256)
                EXTRA_ARGS+=(-ctk q4_0 -ctv q4_0)
                ;;
        esac
        ;;
    qwen27B)
        MODEL_PATH="$BASE_DIR/models/Qwen3.8-27B-GGUF/Qwen3.8-27B-UD-Q4_K_XL.gguf"

        if (( CONTEXT >= 128 )); then
            EXTRA_ARGS+=(-ctk q8_0 -ctv q8_0)
        else
            EXTRA_ARGS+=(-ctk f16 -ctv f16)
        fi
        ;;

    qwen80B)
        MODEL_PATH="$BASE_DIR/models/Qwen3-Coder-Next-GGUF/Qwen3-Coder-Next-UD-Q4_K_XL.gguf"

        case "$CONTEXT" in
            32|64)
                EXTRA_ARGS+=(-ncmoe 28 -ctk f16 -ctv f16)
                ;;
            100)
                EXTRA_ARGS+=(-ncmoe 28 -ctk q8_0 -ctv q8_0)
                ;;
            128)
                EXTRA_ARGS+=(-ncmoe 30 -ctk q8_0 -ctv q8_0)
                ;;
            256)
                EXTRA_ARGS+=(-ncmoe 32 -ctk q8_0 -ctv q8_0)
                ;;
        esac
        ;;

    *)
        echo "Unknown model: $MODEL"
        echo "Available models: qwen4, qwen27B, qwen80B"
        exit 1
        ;;
esac

if [[ ! -f "$MODEL_PATH" ]]; then
    echo "Model not found: $MODEL_PATH"
    exit 1
fi

SERVER="$BASE_DIR/build-native/bin/llama-server"

if [[ ! -x "$SERVER" ]]; then
    echo "Server binary not found: $SERVER"
    exit 1
fi

echo "Starting llama-server..."
echo "Model:   $MODEL"
echo "Context: $CTX_SIZE tokens"
echo "Threads: $THREADS"
echo "Host:    $HOST"
echo "Port:    $PORT"
echo "Options: ${EXTRA_ARGS[*]}"
echo "Log:     $LOG_FILE"

nohup "$SERVER" \
    -m "$MODEL_PATH" \
    -ngl 99 \
    -t "$THREADS" \
    -tb "$THREADS" \
    -fa on \
    --jinja \
    -c "$CTX_SIZE" \
    -np 1 \
    -b 2048 \
    -ub 512 \
    --host "$HOST" \
    --port "$PORT" \
    --alias "$MODEL" \
    "${EXTRA_ARGS[@]}" \
    > "$LOG_FILE" 2>&1 < /dev/null &

PID=$!
echo "$PID" > "$PID_FILE"

sleep 2

if kill -0 "$PID" 2>/dev/null; then
    echo ""
    echo "Server launched (PID: $PID)"
    echo "API: http://$HOST:$PORT"
    echo "Logs: tail -f $LOG_FILE"
else
    echo "Server failed to start."
    tail -n 30 "$LOG_FILE"
    rm -f "$PID_FILE"
    exit 1
fi

