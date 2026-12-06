#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$(realpath "$0")")/.."
model=qwen80B; context=128; host=127.0.0.1; port=8080
for arg in "$@"; do
  case "$arg" in
    model=*) model=${arg#*=};;
    context=*) context=${arg#*=};;
    host=*) host=${arg#*=};;
    port=*) port=${arg#*=};;
    *) echo "Unknown argument: $arg"; exit 1;;
  esac
done
case "$context" in 32|64|100|128|256) ;; *) exit 1;; esac
kv=q8_0; extra=()
case "$model" in
  qwen80B)
    file=models/Qwen3-Coder-Next-GGUF/Qwen3-Coder-Next-UD-Q4_K_XL.gguf
    case "$context" in
      32|64) moe=28; kv=f16;;
      100) moe=28;; 128) moe=30;; 256) moe=32;;
    esac
    extra=(-ncmoe "$moe");;
  qwen27B)
    file=models/Qwen3.8-27B-GGUF/Qwen3.8-27B-UD-Q4_K_XL.gguf
    if (( context < 128 )); then kv=f16; else echo 'Warning: context unverified'; fi;;
  *) echo 'Unknown model'; exit 1;;
esac
server="$PWD/engine/build-native/bin/llama-server"
[[ -x "$server" && -f "$file" ]] || { echo 'Missing binary or model'; exit 1; }
if [[ -f llama-server.pid ]]; then
  read -r pid < llama-server.pid
  if [[ "$pid" =~ ^[1-9][0-9]*$ ]] && kill -0 "$pid" 2>/dev/null; then
    echo 'Server already running or PID occupied'; exit 1
  fi
fi
if [[ "$host" != 127.0.0.1 ]]; then
  extra+=(--api-key "${LLAMA_API_KEY:?Set LLAMA_API_KEY for network access}")
elif [[ -n "${LLAMA_API_KEY:-}" ]]; then extra+=(--api-key "$LLAMA_API_KEY"); fi
nohup "$server" -m "$file" -ngl 99 "${extra[@]}" \
  -t 16 -tb 16 -fa on --jinja -ctk "$kv" -ctv "$kv" \
  -c "$((context * 1024))" -np 1 -b 2048 -ub 512 \
  --host "$host" --port "$port" --alias "$model" \
  > llama-server.log 2>&1 < /dev/null &
echo $! > llama-server.pid
echo "Launched $model; check /health and llama-server.log"
