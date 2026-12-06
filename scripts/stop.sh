#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$(realpath "$0")")/.."
[[ -f llama-server.pid ]] || exit 0
read -r pid < llama-server.pid
[[ "$pid" =~ ^[1-9][0-9]*$ ]] || exit 1
if ! kill -0 "$pid" 2>/dev/null; then rm llama-server.pid; exit 0; fi
[[ "$(readlink -f "/proc/$pid/exe")" == "$PWD/engine/build-native/bin/llama-server" ]] || { echo 'PID mismatch'; exit 1; }
kill -TERM "$pid"
for ((i=0;i<30;i++)); do
  if ! kill -0 "$pid" 2>/dev/null || [[ ! -e "/proc/$pid/exe" ]]; then rm llama-server.pid; exit 0; fi
  sleep 1
done
echo 'Shutdown timed out; inspect manually'; exit 1
