# Build your own local AI coding agent with Claude Code, llama.cpp and LiteLLM

In [Part 1](https://www.linkedin.com/pulse/beyond-token-costs-running-80b-ai-coding-model-single-karel-becerra-rvwee/), I shared how my RTX 4090 workstation ran Qwen3-Coder-Next 80B at nearly 37 tokens/s with 256K context. Now let's look at the engineering behind the experiment — and how to build a reusable local coding stack.

![Architecture diagram: Claude Code to LiteLLM to llama.cpp with CUDA to RTX 4090 and Ryzen 7950X](../illustrations/05-architecture.png)

The idea is simple: keep Claude Code as the developer interface, use LiteLLM as the API gateway, and let llama.cpp handle inference on my workstation.

## 1. Build the inference engine

The [companion repository](https://github.com/karelbecerra/local-agentic-coding-stack) includes scripts/build.sh, which checks out the benchmarked llama.cpp revision (1d2869c6e), compiles with GCC 12 and CUDA 13, and targets the RTX 4090's SM89 architecture. Install the CUDA toolkit, GCC 12, CMake, Ninja and Git first.

Place the GGUF model files under the models directory as described in the repository README. The 80B model uses UD-Q4_K_XL weights and occupies 46.20 GiB. The weights are not included in the repository.

## 2. Start the model and disconnect from SSH

I wanted a simple command that selected both model and context size. The start script uses nohup, writes a PID file and redirects logs. The stop script checks the process before sending a termination signal.

![Commands to start the model server, check its health and stop it](../illustrations/07-launch.png)

The server defaults to localhost. If LiteLLM runs in Docker, bind to an accessible interface, configure a backend API key and restrict access using a firewall. The example uses a network bind for this reason.

## 3. Choose a context configuration

My preferred starting point is 128K with 30 CPU MoE layers, 16 CPU threads, Flash Attention, Q8 key/value caches and one parallel slot.

![llama-server command line for the 128K configuration](../illustrations/08-server.png)

The 256K option uses 32 CPU MoE layers. These are hardware-specific starting points, not universal settings. The exact 128K server configuration is not the same as the 29-layer decode benchmark.

## 4. Configure LiteLLM

The gateway exposes the alias agent-local-qwen and routes it to openai/qwen80B at the llama.cpp OpenAI-compatible endpoint. The repository includes config/litellm.yaml and an environment template.

![Excerpt of the LiteLLM gateway configuration](../illustrations/12-litellm.png)

I use a 900-second timeout because a full 128K prefill took nearly five minutes in the benchmark. The configured budget is 114,688 input tokens and 16,384 output tokens, totaling 131,072. These metadata values do not physically partition the cache or guarantee client-side enforcement.

On Linux Docker, map host.docker.internal to host-gateway. Keep the llama.cpp backend key separate from the LiteLLM virtual key used by the client. Use TLS or an SSH tunnel for remote access rather than sending credentials over untrusted networks.

## 5. Connect Claude Code

The launcher sets the Anthropic-compatible base URL, authenticates with the LiteLLM virtual key, and selects the local alias. It also sets model defaults and context-related environment variables that should be checked against the installed Claude Code version.

![Commands to connect Claude Code through LiteLLM](../illustrations/09-claude.png)

I keep my standard Claude command separate from the local launcher so I can switch between cloud and local inference. Before starting a real coding task, check /status and /context, and test the gateway's /v1/messages endpoint, including tool calls.

## 6. Benchmark before optimizing

The repository includes the actual benchmark data and commands for context scaling, prompt processing and CPU thread tuning. On my machine, 16 threads were a good starting point; 32 CPU MoE layers worked well for 256K.

![Bar chart of 256K generation speed by CPU MoE layers: 32 and 31 layers are effectively tied for fastest](../illustrations/11-offload.png)

Measure prefill and decode separately. A large context is useful, but a full 256K prefill took approximately 10 minutes. Effective prefix reuse could make a substantial difference during agentic sessions.

## What comes next

This setup demonstrates local inference capacity, not proven parity with cloud coding agents. I'm still validating end-to-end tool calling, context compaction, cache reuse and real TypeScript development quality. The scripts are provided as a reproducible starting point and should be tested in your environment.

Companion repository: [github.com/karelbecerra/local-agentic-coding-stack](https://github.com/karelbecerra/local-agentic-coding-stack)

If you're building something similar, I'd love to compare notes — especially on tool-call reliability and prompt caching.

#LocalAI #ClaudeCode #LiteLLM #LlamaCpp #Qwen #AIEngineering #OpenSource
