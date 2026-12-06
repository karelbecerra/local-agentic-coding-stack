#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$(realpath "$0")")/.."
b=engine/build-native/bin/llama-bench
m=models/Qwen3-Coder-Next-GGUF/Qwen3-Coder-Next-UD-Q4_K_XL.gguf
"$b" -m "$m" -ngl 99 -ncmoe 28 -t 16 -p 0 -n 256 -d 0,8192,16384,32768,65536 -r 3
"$b" -m "$m" -ngl 99 -ncmoe 28 -t 16 -fa 1 -ctk q8_0 -ctv q8_0 -p 0 -n 256 -d 65536,102400 -r 3
"$b" -m "$m" -ngl 99 -ncmoe 29 -t 16 -fa 1 -ctk q8_0 -ctv q8_0 -p 0 -n 256 -d 131072 -r 3
"$b" -m "$m" -ngl 99 -ncmoe 32 -t 16 -fa 1 -ctk q8_0 -ctv q8_0 -p 0 -n 256 -d 261888 -r 3
"$b" -m "$m" -ngl 99 -ncmoe 32 -t 16 -fa 1 -ctk q8_0 -ctv q8_0 -p 4096,8192,16384,32768,65536,102400,131072,262144 -n 0 -r 1
"$b" -m "$m" -ngl 99 -ncmoe 28 -t 8,12,16,20,24,32 -p 4096 -n 256 -r 3
