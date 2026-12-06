# Local agentic coding stack

Benchmark-driven Qwen3-Coder-Next 80B inference on RTX 4090 (24 GB), Ryzen 7950X, 64 GB DDR5-4800, Ubuntu 22.04.5, CUDA 13.0, driver 580.196.07. llama.cpp build 10415 / 1d2869c6e.

## Quick start
Install Git, CMake, Ninja, GCC/G++ 12 and CUDA 13. Run `./scripts/build.sh` from a fresh checkout (clones engine/). Obtain the GGUF weights separately and place them at:

- `models/Qwen3-Coder-Next-GGUF/Qwen3-Coder-Next-UD-Q4_K_XL.gguf`
- `models/Qwen3.8-27B-GGUF/Qwen3.8-27B-UD-Q4_K_XL.gguf` (optional; filename as used in experiment)

Run `./scripts/start.sh model=qwen80B context=128`. Check `curl http://localhost:8080/health` and `tail -f llama-server.log`. Stop with `./scripts/stop.sh`. Context values are multiples of 1024. 27B above 100K is unverified.

## Gateway
Use config/litellm.yaml with an existing LiteLLM deployment. For Docker on Linux add `extra_hosts: ["host.docker.internal:host-gateway"]` to the service. Set LLAMA_API_KEY and LITELLM_MASTER_KEY in its environment. On the host export the same LLAMA_API_KEY and start with `host=0.0.0.0`; restrict port 8080 to trusted clients/firewall. Use TLS or SSH tunneling for remote traffic. Generate a LiteLLM virtual key for the client, export LITELLM_KEY and LITELLM_URL, then run `./scripts/claude-local.sh` from your project. Check /status and /context. The launcher does not guarantee that every context variable is honored by every Claude Code version. Never commit real keys.

## Benchmarks
Run scripts/benchmark.sh with server stopped. CSV files contain observed results, not predictions. 80B generation uses different MoE/KV configurations; prefill uses 32 CPU MoE layers and Q8 cache, one repetition. The 128K decode point used 131072 prefix tokens plus 256 generated; 256K used 261888 + 256. 27B data are from the separate fully GPU-offloaded runs. The 128K server uses 30 CPU MoE layers rather than benchmarked 29. No end-to-end coding quality or cache reuse validation is claimed. Scripts are reference implementations, not tested here on GPU hardware. Model files and software dependencies are not bundled. See illustrations/ and articles/ for publication materials.
