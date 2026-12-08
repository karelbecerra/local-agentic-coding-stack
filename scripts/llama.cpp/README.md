# llama.cpp server scripts

These scripts build, start and stop the model server. **Run them on the Ubuntu server with the NVIDIA GPU**, not on your laptop.

For the full setup, including LiteLLM and Claude Code, see the [scripts guide](../README.md).

| Script | What it does | When |
| --- | --- | --- |
| [`build.sh`](build.sh) | Downloads and compiles llama.cpp | Once |
| [`download.sh`](download.sh) | Downloads the Qwen4 35B model | Once, only for `qwen4` |
| [`start.sh`](start.sh) | Starts `llama-server` in the background | Each time you need the model |
| [`stop.sh`](stop.sh) | Stops it and frees the GPU memory | When you are done |

## First-time setup

Check the [requirements](../../README.md#requirements) first. Run these commands in Bash, from the **repository root**.

**1. Build llama.cpp.** The build goes into `scripts/engine/`, but `start.sh` looks for it in its own folder, so link the two:

```bash
./scripts/llama.cpp/build.sh
ln -s ../engine/build-native scripts/llama.cpp/build-native
```

**2. Download a model.** You need the [Hugging Face CLI](https://huggingface.co/docs/huggingface_hub/guides/cli). Pick at least one:

```bash
# qwen80B (default, about 47 GiB)
hf download unsloth/Qwen3-Coder-Next-GGUF \
  Qwen3-Coder-Next-UD-Q4_K_XL.gguf \
  --local-dir scripts/llama.cpp/models/Qwen3-Coder-Next-GGUF

# qwen27B (about 17 GiB)
hf download unsloth/Qwen3.8-27B-GGUF \
  Qwen3.8-27B-UD-Q4_K_XL.gguf \
  --local-dir scripts/llama.cpp/models/Qwen3.8-27B-GGUF

# qwen4
bash scripts/llama.cpp/download.sh
```

<details>
<summary>Already have <code>engine/</code> and <code>models/</code> in the repository root?</summary>

That was the previous layout. Link to those folders instead of building and downloading again:

```bash
ln -s ../../engine/build-native scripts/llama.cpp/build-native
ln -s ../../models scripts/llama.cpp/models
```

</details>

When you finish, the folder looks like this:

```text
scripts/llama.cpp/
├── build-native/        Link to the compiled programs
├── models/              Model weights
├── llama-server.log     Created by start.sh
└── llama-server.pid     Created by start.sh
```

## Start the server

The remaining commands run from this folder:

```bash
cd scripts/llama.cpp
./start.sh
```

With no options, this starts the 80B model with a 128K context, reachable only from the server itself.

| Option | Values | Default |
| --- | --- | --- |
| `model` | `qwen80B`, `qwen27B`, `qwen4` | `qwen80B` |
| `context` | `32`, `64`, `100`, `128`, `256` (× 1024 tokens) | `128` |
| `host` | Address to listen on | `127.0.0.1` |
| `port` | Port to listen on | `8080` |
| `threads` | CPU threads | `16` |

### Examples

```bash
# 27B with 64K context
./start.sh model=qwen27B context=64

# 27B with 128K context
./start.sh model=qwen27B context=128

# 80B with 100K context
./start.sh model=qwen80B context=100

# 80B with 256K context
./start.sh model=qwen80B context=256

# Custom port
./start.sh model=qwen80B context=128 port=8081

# Qwen4 without thinking, for faster replies
REASONING=off ./start.sh model=qwen4
```

### Allow network or Docker access

LiteLLM runs in a container, so it needs `host=0.0.0.0`. Load your [API keys](../../README.md#step-1-create-your-keys) first:

```bash
set -a; source ../../.env; set +a
./start.sh model=qwen80B context=128 host=0.0.0.0
```

> [!WARNING]
> `host=0.0.0.0` opens the port on every network interface. `start.sh` does not check for an API key: if `LLAMA_API_KEY` is not set, **anyone who can reach the port can use the model**. Set the key and restrict the port with a firewall.

## Check that it works

```bash
curl http://localhost:8080/health   # {"status":"ok"} when the model is ready
tail -f llama-server.log            # watch it load; Ctrl+C to stop watching
nvidia-smi                          # GPU memory in use
```

"Server launched" means the process is running. The model may still be loading, and `/health` returns `503` until it is ready.

## Stop the server

```bash
./stop.sh
```

It asks `llama-server` to shut down and forces it to stop after 30 seconds. Stop the server before you switch models or change options.

## Model presets

`start.sh` picks the memory settings for each model and context size.

| `context` | `qwen80B` | `qwen27B` | `qwen4` |
| --- | --- | --- | --- |
| `32`, `64` | 28 MoE layers on CPU, f16 cache | f16 cache | f16 cache |
| `100` | 28 MoE layers on CPU, q8_0 cache | f16 cache | q8_0 cache |
| `128` | 30 MoE layers on CPU, q8_0 cache | q8_0 cache | q8_0 cache |
| `256` | 32 MoE layers on CPU, q8_0 cache | q8_0 cache | q4_0 cache |

- **`qwen80B`** has [measured speeds](../../README.md#80b-context-presets) for each context size.
- **`qwen27B`** is unverified above 100K.
- **`qwen4`** has no published benchmarks yet. It also loads a vision projector, which runs on the CPU. Thinking is on by default with `REASONING=high`.

## Troubleshooting

| Problem | What to do |
| --- | --- |
| `Server binary not found` | Build llama.cpp and create the `build-native` link ([setup](#first-time-setup)) |
| `Model not found` | Download the model to the path shown in the message |
| `Server already running` | Run `./stop.sh` first |
| `build.sh` says `engine` already exists | From the repository root, run `rm -rf scripts/engine`, then build again |
| `Server failed to start` | Read the log lines it prints; the full log is in `llama-server.log` |
| `invalid argument` with `qwen4` | Your llama.cpp build does not support an option this preset uses; it needs a newer version |
| Out of memory | Close other GPU apps or use a smaller `context`; for `qwen80B`, you can also raise `-ncmoe` in `start.sh` |
| `401` from the server | It was started with `LLAMA_API_KEY` set; send `Authorization: Bearer <key>` |
