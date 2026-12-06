# Local agentic coding stack

![80 billion parameters, one GPU, zero API token fees: local AI coding on an RTX 4090](illustrations/zero-api-fees-local-ai-power.png)

Run **Qwen3-Coder-Next 80B** on a single RTX 4090 and use it as the model behind **Claude Code**.

📖 **Read the story on LinkedIn:** [Beyond Token Costs: Running an 80B AI Coding Model on a Single RTX 4090](https://www.linkedin.com/pulse/beyond-token-costs-running-80b-ai-coding-model-single-karel-becerra-rvwee/)

![Architecture diagram: Claude Code to LiteLLM to llama.cpp with CUDA to RTX 4090 and Ryzen 7950X](illustrations/05-architecture.png)

| Layer | Role | Default address |
| --- | --- | --- |
| Claude Code | Coding agent you interact with | Your terminal |
| LiteLLM | Translates Anthropic-style requests and checks client keys | `localhost:4000` |
| llama.cpp | Runs the model across GPU and CPU | `localhost:8080` |

The 80B weights take 46.2 GiB, so they do not fit in 24 GB of VRAM. llama.cpp keeps some of the mixture-of-experts (MoE) weights in system RAM and the rest of the model on the GPU.

## Contents

- [Requirements](#requirements)
- [Part 1: Run the model](#part-1-run-the-model)
- [Part 2: Connect Claude Code](#part-2-connect-claude-code)
- [Configuration](#configuration)
- [Benchmarks](#benchmarks)
- [Troubleshooting](#troubleshooting)
- [Limitations](#limitations)
- [Articles](#articles)

Using a Mac as the client and Ubuntu as the server? The [scripts guide](scripts/README.md) shows what to run on each machine.

## Requirements

These are the versions used for the benchmarks. Other hardware will need different settings.

| Component | Tested with |
| --- | --- |
| GPU | RTX 4090 (24 GB), driver 580.196.07 |
| CPU | Ryzen 7950X (16 cores) |
| RAM | 64 GB DDR5-4800 |
| Disk | About 47 GiB for the 80B weights, plus 17 GiB for the optional 27B |
| OS | Ubuntu 22.04.5 |
| CUDA toolkit | 13.0, installed at `/usr/local/cuda` |
| Compiler | GCC/G++ 12 |
| llama.cpp | Build 10415, commit `1d2869c6e` |

Part 2 also needs [Docker](https://docs.docker.com/engine/install/) and [Claude Code](https://code.claude.com/docs/en/setup).

## Part 1: Run the model

### Step 1. Install the build tools

```bash
sudo apt update
sudo apt install -y git curl cmake ninja-build gcc-12 g++-12
```

Install the [CUDA toolkit](https://developer.nvidia.com/cuda-downloads) separately, then check that the GPU and compiler are available:

```bash
nvidia-smi
/usr/local/cuda/bin/nvcc --version
```

### Step 2. Clone this repository

```bash
git clone https://github.com/karelbecerra/local-agentic-coding-stack.git
cd local-agentic-coding-stack
```

Run all the following commands from this directory unless a step says otherwise.

### Step 3. Build llama.cpp

```bash
./scripts/build.sh
```

This clones llama.cpp into `engine/`, checks out the benchmarked commit and compiles it for the RTX 4090. Check the result:

```bash
./engine/build-native/bin/llama-server --version
```

### Step 4. Download the model

Install the [Hugging Face CLI](https://huggingface.co/docs/huggingface_hub/guides/cli), then download the 80B weights:

```bash
hf download unsloth/Qwen3-Coder-Next-GGUF \
  Qwen3-Coder-Next-UD-Q4_K_XL.gguf \
  --local-dir models/Qwen3-Coder-Next-GGUF
```

<details>
<summary>Optional: download the 27B model too</summary>

```bash
hf download unsloth/Qwen3.8-27B-GGUF \
  Qwen3.8-27B-UD-Q4_K_XL.gguf \
  --local-dir models/Qwen3.8-27B-GGUF
```

</details>

The start script expects these exact paths:

```text
models/
├── Qwen3-Coder-Next-GGUF/
│   └── Qwen3-Coder-Next-UD-Q4_K_XL.gguf
└── Qwen3.8-27B-GGUF/                      # optional
    └── Qwen3.8-27B-UD-Q4_K_XL.gguf
```

### Step 5. Start the server

```bash
./scripts/start.sh model=qwen80B context=128
```

The server runs in the background and keeps running after you disconnect from SSH. Watch it load (press `Ctrl+C` to stop watching):

```bash
tail -f llama-server.log
```

### Step 6. Test it

```bash
curl http://localhost:8080/health
```

You will get a `503` with `Loading model` until the model is ready, then `{"status":"ok"}`. Now send a prompt:

```bash
curl http://localhost:8080/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{
    "model": "qwen80B",
    "messages": [{"role": "user", "content": "Write a TypeScript function that reverses a string."}],
    "max_tokens": 256
  }'
```

### Step 7. Stop the server

```bash
./scripts/stop.sh
```

Stop it before continuing, because Part 2 restarts it with different network settings.

## Part 2: Connect Claude Code

These steps run LiteLLM in Docker on the same Linux machine as the model. If you already have a LiteLLM deployment, add the model from [`config/litellm.yaml`](config/litellm.yaml) to it and skip Step 4.

### Step 1. Create your keys

```bash
cp config/.env.example .env
openssl rand -hex 32   # run once per key
```

Edit `.env` and replace the placeholders:

```bash
LLAMA_API_KEY=<first-random-value>
LITELLM_MASTER_KEY=sk-<second-random-value>
LITELLM_KEY=sk-<second-random-value>
LITELLM_URL=http://localhost:4000
```

| Variable | Purpose |
| --- | --- |
| `LLAMA_API_KEY` | LiteLLM uses it to access llama.cpp |
| `LITELLM_MASTER_KEY` | LiteLLM admin key; must start with `sk-` |
| `LITELLM_KEY` | Claude Code uses it to access LiteLLM |
| `LITELLM_URL` | Where Claude Code finds LiteLLM |

For a personal setup, `LITELLM_KEY` can be the same as the master key. To share the gateway, use a [virtual key](#use-a-virtual-key) instead.

`.env` is ignored by Git. Never commit real keys.

### Step 2. Load the keys

The scripts do not read `.env` themselves. Run this in every new terminal:

```bash
set -a; source .env; set +a
```

### Step 3. Start the model for Docker access

LiteLLM runs inside a container, so it cannot reach a server bound only to `127.0.0.1`:

```bash
./scripts/start.sh model=qwen80B context=128 host=0.0.0.0
```

> [!WARNING]
> `host=0.0.0.0` exposes port 8080 on every network interface. Use a firewall to restrict it to trusted clients. The script refuses to start this way without `LLAMA_API_KEY`.

### Step 4. Start LiteLLM

```bash
docker run -d --name litellm \
  -p 127.0.0.1:4000:4000 \
  --add-host host.docker.internal:host-gateway \
  -e LLAMA_API_KEY \
  -e LITELLM_MASTER_KEY \
  -v "$PWD/config/litellm.yaml:/app/config.yaml:ro" \
  docker.litellm.ai/berriai/litellm:latest \
  --config /app/config.yaml
```

<details>
<summary>Using Docker Compose instead?</summary>

Add this to your LiteLLM service:

```yaml
extra_hosts:
  - "host.docker.internal:host-gateway"
```

</details>

### Step 5. Test the gateway

Check that LiteLLM is running:

```bash
curl http://localhost:4000/health/liveliness
```

Then send a request through the whole stack, using the same API format as Claude Code:

```bash
curl "$LITELLM_URL/v1/messages" \
  -H "Authorization: Bearer $LITELLM_KEY" \
  -H "Content-Type: application/json" \
  -H "anthropic-version: 2023-06-01" \
  -d '{
    "model": "agent-local-qwen",
    "max_tokens": 128,
    "messages": [{"role": "user", "content": "Say hello."}]
  }'
```

### Step 6. Launch Claude Code

In the same terminal, go to the project you want to work on and run the launcher by its full path:

```bash
cd ~/my-project
/path/to/local-agentic-coding-stack/scripts/claude-local.sh
```

Inside Claude Code, run these to confirm the model and context size:

```text
/status
/context
```

The launcher only affects that session. Your normal `claude` command is unchanged.

### Connect from another computer

For a full MacBook Pro and Ubuntu server walkthrough, see the [scripts guide](scripts/README.md).

Keep LiteLLM private and open an SSH tunnel from your laptop:

```bash
ssh -N -L 4000:localhost:4000 user@workstation
```

With the tunnel open, clone this repository on the laptop, then run the launcher from a second terminal:

```bash
export LITELLM_URL="http://localhost:4000"
export LITELLM_KEY="<your-litellm-key>"
/path/to/local-agentic-coding-stack/scripts/claude-local.sh
```

### Use a virtual key

Virtual keys let you give each client its own key without sharing the master key. They require LiteLLM to have a PostgreSQL database, which the container in Step 4 does not have. See the [LiteLLM guide](https://docs.litellm.ai/docs/proxy/virtual_keys) for the setup, then generate a key:

```bash
curl "$LITELLM_URL/key/generate" \
  -H "Authorization: Bearer $LITELLM_MASTER_KEY" \
  -H "Content-Type: application/json" \
  -d '{"models": ["agent-local-qwen"]}'
```

Use the returned `key` as `LITELLM_KEY`.

### Shut everything down

```bash
docker rm -f litellm
./scripts/stop.sh
```

## Configuration

### Start options

```bash
./scripts/start.sh model=qwen80B context=128 host=127.0.0.1 port=8080
```

| Option | Values | Default |
| --- | --- | --- |
| `model` | `qwen80B`, `qwen27B` | `qwen80B` |
| `context` | `32`, `64`, `100`, `128`, `256` (× 1024 tokens) | `128` |
| `host` | Address to listen on | `127.0.0.1` |
| `port` | Port to listen on | `8080` |

### 80B context presets

The start script picks these settings for you. **128K is the recommended starting point.**

| `context` | MoE layers on CPU | KV cache | Measured generation | Time to read a full, uncached prompt |
| --- | --- | --- | --- | --- |
| `32` | 28 | f16 | 56.30 tokens/s | about 1 min 13 s |
| `64` | 28 | f16 | 53.16 tokens/s | about 2 min 27 s |
| `100` | 28 | q8_0 | 49.58 tokens/s | about 3 min 50 s |
| `128` | 30 | q8_0 | 46.37 tokens/s (with 29 layers) | about 4 min 57 s |
| `256` | 32 | q8_0 | 36.98 tokens/s | about 10 min 12 s |

Prompt times are calculated from prefill benchmarks that used 32 CPU MoE layers and a Q8 cache. The 27B model is unverified above 100K.

### Changing the context size for Claude Code

The gateway and launcher are set up for 128K. If you start the server with a different `context`, update these too:

| File | Settings |
| --- | --- |
| [`config/litellm.yaml`](config/litellm.yaml) | `max_input_tokens`, `max_output_tokens` |
| [`scripts/claude-local.sh`](scripts/claude-local.sh) | `CLAUDE_CODE_MAX_CONTEXT_TOKENS`, `CLAUDE_CODE_AUTO_COMPACT_WINDOW`, `CLAUDE_CODE_MAX_OUTPUT_TOKENS` |

Input plus output tokens must fit in the server's context. For 128K, that is 114,688 + 16,384 = 131,072. Not every Claude Code version honors every context variable, so confirm with `/context`.

## Benchmarks

**The 80B generates faster.** At 100K context it reaches 49.58 tokens/s, against 35.61 for the 27B.

![Line chart of generation speed by context depth: the 80B model is faster than the 27B at every depth tested on both](illustrations/01-generation.png)

**The 27B reads new prompts faster.** At 100K it processes 2,137.52 tokens/s, against 445.92 for the 80B.

![Line chart of prompt processing speed by prompt length: the 27B model is far faster than the 80B](illustrations/02-prefill.png)

### Run them yourself

Stop the server first so the GPU memory is free:

```bash
./scripts/stop.sh
./scripts/benchmark.sh
```

The script covers the 80B model. Results are printed to the terminal.

### Data

| File | Contents |
| --- | --- |
| [`generation.csv`](benchmarks/generation.csv) | Generation speed by context depth |
| [`prefill.csv`](benchmarks/prefill.csv) | Prompt processing speed by prompt length |
| [`offload_256k.csv`](benchmarks/offload_256k.csv) | 256K generation speed by CPU MoE layers |
| [`threads.csv`](benchmarks/threads.csv) | Generation speed by CPU thread count |

### How they were measured

- All values are observed results, not predictions.
- 80B generation uses different MoE and KV cache settings at different depths.
- 80B prefill uses 32 CPU MoE layers, a Q8 cache and one repetition.
- The 128K generation test used 131,072 prefix tokens plus 256 generated. The 256K test used 261,888 plus 256.
- 27B results come from separate runs with the model fully on the GPU.

## Troubleshooting

| Problem | What to do |
| --- | --- |
| `build.sh` says `engine` already exists | Delete the old build with `rm -rf engine`, then run it again |
| `start.sh` exits without a message | Use a supported `context`: `32`, `64`, `100`, `128` or `256` |
| `Missing binary or model` | Finish the build and check the model path in [Part 1, Step 4](#step-4-download-the-model) |
| `Server already running or PID occupied` | Run `./scripts/stop.sh` first |
| `/health` returns `503` | The model is still loading; watch `llama-server.log` |
| Out of memory, or the context fails to create | Close other GPU apps, use a smaller `context`, or raise the `moe` value in `scripts/start.sh` |
| `401` from port 8080 | The server was started with `LLAMA_API_KEY` set; send it as `Authorization: Bearer <key>` |
| `401` from port 4000 | Check that `LITELLM_KEY` matches a valid LiteLLM key |
| LiteLLM cannot reach the model | Start the server with `host=0.0.0.0` and allow Docker through the firewall (see below) |
| The first reply takes minutes | Expected with a long new prompt; see the [preset table](#80b-context-presets) |

If you use `ufw`, this lets containers on Docker's default network reach the model:

```bash
sudo ufw allow in on docker0 to any port 8080 proto tcp
```

For anything else, start with the logs:

```bash
tail -n 50 llama-server.log
docker logs --tail 50 litellm
```

## Limitations

- Coding quality, tool calling and cache reuse have not been validated end to end.
- The scripts are reference implementations. Test them in your own environment.
- Model weights and software dependencies are not included.

## Project structure

```text
├── articles/        Write-ups of the experiment
├── benchmarks/      Measured results (CSV)
├── config/          LiteLLM config and environment template
├── illustrations/   Charts and diagrams
└── scripts/         See scripts/README.md for a guide to each one
    ├── build.sh         Build llama.cpp
    ├── start.sh         Start the model server
    ├── stop.sh          Stop the model server
    ├── benchmark.sh     Run the 80B benchmarks
    └── claude-local.sh  Launch Claude Code with the local model
```

## Articles

[![80 billion parameters, one GPU, zero API token fees: 60.19 tokens/s peak generation and a 256K context window on an RTX 4090](illustrations/80B-coding-model-one-gpu.png)](https://www.linkedin.com/pulse/beyond-token-costs-running-80b-ai-coding-model-single-karel-becerra-rvwee/)

The 60.19 tokens/s peak was measured at short context. At 256K, generation runs at 36.98 tokens/s.

| Part | On LinkedIn | In this repository |
| --- | --- | --- |
| 1 | [Beyond Token Costs: Running an 80B AI Coding Model on a Single RTX 4090](https://www.linkedin.com/pulse/beyond-token-costs-running-80b-ai-coding-model-single-karel-becerra-rvwee/) | [I ran an 80B coding model on a single RTX 4090. Here's what I learned.](articles/article-1.md) |
| 2 | — | [Build your own local AI coding agent with Claude Code, llama.cpp and LiteLLM](articles/article-2.md) |

## License

[MIT](LICENSE)
