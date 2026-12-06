# Local agentic coding stack

Benchmark-driven Qwen3-Coder-Next 80B inference on a single RTX 4090, connected to Claude Code through LiteLLM and llama.cpp.

![Architecture diagram: Claude Code to LiteLLM to llama.cpp with CUDA to RTX 4090 and Ryzen 7950X](illustrations/05-architecture.png)

## Test environment

| Component | Version |
| --- | --- |
| GPU | RTX 4090 (24 GB), driver 580.196.07 |
| CPU | Ryzen 7950X |
| RAM | 64 GB DDR5-4800 |
| OS | Ubuntu 22.04.5 |
| CUDA | 13.0 |
| llama.cpp | build 10415 / `1d2869c6e` |

## Quick start

1. Install Git, CMake, Ninja, GCC/G++ 12 and CUDA 13.

2. Build llama.cpp from a fresh checkout of this repository. The script clones it into `engine/`.

   ```bash
   ./scripts/build.sh
   ```

3. Obtain the GGUF weights separately and place them at:

   - `models/Qwen3-Coder-Next-GGUF/Qwen3-Coder-Next-UD-Q4_K_XL.gguf`
   - `models/Qwen3.8-27B-GGUF/Qwen3.8-27B-UD-Q4_K_XL.gguf` (optional; filename as used in the experiment)

4. Start the server.

   ```bash
   ./scripts/start.sh model=qwen80B context=128
   ```

5. Check that it is ready.

   ```bash
   curl http://localhost:8080/health
   tail -f llama-server.log
   ```

6. Stop it when you are done.

   ```bash
   ./scripts/stop.sh
   ```

### Start options

| Option | Values | Default |
| --- | --- | --- |
| `model` | `qwen80B`, `qwen27B` | `qwen80B` |
| `context` | `32`, `64`, `100`, `128`, `256` (multiples of 1024 tokens) | `128` |
| `host` | Bind address; anything other than `127.0.0.1` requires `LLAMA_API_KEY` | `127.0.0.1` |
| `port` | Server port | `8080` |

The 27B model above 100K context is unverified.

## Gateway

Use [`config/litellm.yaml`](config/litellm.yaml) with an existing LiteLLM deployment. [`config/.env.example`](config/.env.example) lists the environment variables.

1. For Docker on Linux, add this to the LiteLLM service:

   ```yaml
   extra_hosts: ["host.docker.internal:host-gateway"]
   ```

2. Set `LLAMA_API_KEY` and `LITELLM_MASTER_KEY` in the LiteLLM environment.

3. On the host, export the same `LLAMA_API_KEY` and start the server on an accessible interface:

   ```bash
   export LLAMA_API_KEY="<your-server-key>"
   ./scripts/start.sh model=qwen80B context=128 host=0.0.0.0
   ```

4. Generate a LiteLLM virtual key for the client, then run the launcher from your project directory:

   ```bash
   export LITELLM_URL="http://localhost:4000"
   export LITELLM_KEY="<your-virtual-key>"
   /path/to/local-agentic-coding-stack/scripts/claude-local.sh
   ```

5. Inside Claude Code, check `/status` and `/context`. The launcher does not guarantee that every context variable is honored by every Claude Code version.

> [!WARNING]
> Restrict port 8080 to trusted clients with a firewall. Use TLS or SSH tunneling for remote traffic. Never commit real keys.

## Benchmarks

![Line chart of generation speed by context depth: the 80B model is faster than the 27B at every depth tested on both](illustrations/01-generation.png)

![Line chart of prompt processing speed by prompt length: the 27B model is far faster than the 80B](illustrations/02-prefill.png)

Run the benchmarks with the server stopped:

```bash
./scripts/benchmark.sh
```

The CSV files contain observed results, not predictions:

| File | Contents |
| --- | --- |
| [`generation.csv`](benchmarks/generation.csv) | Generation speed by context depth |
| [`prefill.csv`](benchmarks/prefill.csv) | Prompt processing speed by prompt length |
| [`offload_256k.csv`](benchmarks/offload_256k.csv) | 256K generation speed by CPU MoE layers |
| [`threads.csv`](benchmarks/threads.csv) | Generation speed by CPU thread count |

### Methodology

- 80B generation uses different MoE/KV configurations at different depths.
- 80B prefill uses 32 CPU MoE layers and Q8 cache, with one repetition.
- The 128K decode point used 131,072 prefix tokens plus 256 generated; 256K used 261,888 + 256.
- 27B data are from separate, fully GPU-offloaded runs.
- The 128K server uses 30 CPU MoE layers rather than the benchmarked 29.

### Limitations

- No end-to-end coding quality or cache reuse validation is claimed.
- The scripts are reference implementations, not tested here on GPU hardware.
- Model files and software dependencies are not bundled.

## Articles

1. [I ran an 80B coding model on a single RTX 4090. Here's what I learned.](articles/article-1.md)
2. [Build your own local AI coding agent with Claude Code, llama.cpp and LiteLLM](articles/article-2.md)

All figures are in [`illustrations/`](illustrations/).

## License

[MIT](LICENSE)
