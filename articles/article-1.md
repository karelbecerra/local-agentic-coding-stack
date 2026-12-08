# I ran an 80B coding model on a single RTX 4090. Here's what I learned.

I wanted to find out whether my everyday development workstation could become a useful local AI coding server — without buying another GPU.

The result surprised me: Qwen3-Coder-Next, a model with nearly 80 billion parameters, generated 36.98 tokens per second with almost 256K tokens already in context. At 100K, it reached 49.58 tokens per second.

![Line chart of generation speed by context depth: the 80B model is faster than the 27B at every depth tested on both](../illustrations/01-generation.png)

## The hardware I already had

An RTX 4090 with 24 GB VRAM, a Ryzen 9 7950X, 64 GB DDR5-4800 and Ubuntu 22.04.5. I compiled llama.cpp with CUDA 13 and GCC 12, targeting SM89. My native build did not materially outperform my previous build, but it made the experiment reproducible.

The 80B model's quantized weights occupy 46.20 GiB. They cannot all fit in the GPU. The solution was not to buy more VRAM, but to distribute the mixture-of-experts weights between CPU and GPU. Only a subset of the model's parameters is active per token.

![Bar chart of MoE expert layer placement at 128K: 18 layers on GPU and 30 on CPU](../illustrations/10-expert-placement.png)

## The most interesting result wasn't the peak speed

I compared the 80B model against a fully GPU-resident Qwen 27B (16.44 GiB), both using UD-Q4_K_XL weights.

At 100K context, the 80B generated 49.58 tokens/s versus 35.61 for the 27B — a 39% advantage. But the 27B processed fresh prompts almost five times faster: 2,137.52 versus 445.92 tokens/s.

![Line chart of prompt processing speed by prompt length: the 27B model is far faster than the 80B](../illustrations/02-prefill.png)

That means a fresh 100K prompt takes about 48 seconds on the 27B, versus 3 minutes 50 seconds on the 80B. Faster generation does not necessarily mean a faster coding agent.

## How I reached 256K

My initial 80B configuration failed at 100K. Switching the key and value caches to Q8_0 and enabling Flash Attention explicitly made 100K possible. Moving more expert layers to CPU then unlocked longer contexts.

![Bar chart of 80B generation speed: 53.16 tokens/s at 64K, 49.58 at 100K, 46.37 at 128K and 36.98 at 256K](../illustrations/03-context.png)

At 256K, 32 CPU MoE layers delivered 36.98 tokens/s; 31 delivered 36.88, and 30 failed to create a context. More GPU offloading was not automatically better. I also found that 16 CPU threads performed slightly better than 8 or 12, while using all 32 logical threads reduced throughput by about 9%.

![Bar chart of 80B generation speed by CPU thread count: 16 threads is fastest and 32 is slowest](../illustrations/04-threads.png)

## Why this matters for coding agents

An agent reads files, calls tools, receives results and repeatedly extends its conversation. If the inference server reuses the prompt prefix, the initial processing cost may become less important.

![Bar chart of estimated response time: the 27B is faster with no prompt reuse, the 80B is faster at 95% reuse](../illustrations/06-cache.png)

In a simplified estimate using the measured 100K rates, a 4,000-token response takes roughly 160 seconds on the 27B and 310 seconds on the 80B without reuse. At 95% reuse, those estimates become 115 and 92 seconds respectively. This is a projection, not a measured Claude Code session.

## My daily configuration

I'm starting with the 80B at 128K, Q8 KV cache and 30 CPU MoE layers. The 29-layer benchmark achieved 46.37 tokens/s at a 131,072-token prefix; the server uses 30 for extra headroom. I'll reserve 256K for unusually large tasks.

![llama-server command line for the 128K configuration](../illustrations/08-server.png)

The benchmark results are synthetic, use different offloading settings at different depths, and do not establish coding quality. Long prefill tests used one repetition. The 256K generation test used 261,888 prefix tokens plus 256 generated tokens.

Next, I want to measure real TypeScript tasks, tool-call reliability and cache reuse. The metric I ultimately care about is reliable software delivered, not just tokens per second.

In [Part 2](https://www.linkedin.com/pulse/build-your-own-local-ai-coding-agent-claude-code-llamacpp-becerra-t0epe/), I'll share the [GitHub](https://github.com/karelbecerra/local-agentic-coding-stack) and architecture so you can reproduce the setup.

What trade-offs have you encountered running coding models locally?

#LocalAI #AgenticAI #LLM #LlamaCpp #Qwen #SoftwareEngineering #CUDA
