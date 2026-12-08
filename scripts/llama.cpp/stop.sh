
#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$(realpath "$0")")"

PID_FILE="$PWD/llama-server.pid"

if [[ ! -f "$PID_FILE" ]]; then
    echo "Server is not running."
    exit 0
fi

PID=$(cat "$PID_FILE")

if ! kill -0 "$PID" 2>/dev/null; then
    echo "Server is not running. Removing stale PID file."
    rm -f "$PID_FILE"
    exit 0
fi

# Avoid killing an unrelated process
if [[ "$(cat "/proc/$PID/comm" 2>/dev/null)" != "llama-server" ]]; then
    echo "PID $PID does not belong to llama-server."
    rm -f "$PID_FILE"
    exit 1
fi

echo "Stopping llama-server (PID: $PID)..."

kill -TERM "$PID"

for ((i=0; i<30; i++)); do
    if ! kill -0 "$PID" 2>/dev/null; then
        rm -f "$PID_FILE"
        echo "Server stopped."
        exit 0
    fi

    sleep 1
done

echo "Graceful shutdown timed out. Forcing stop..."
kill -KILL "$PID" 2>/dev/null || true

rm -f "$PID_FILE"

echo "Server stopped."

