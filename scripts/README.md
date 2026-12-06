# Scripts

What each script does, in the order you use it, and **which machine runs it**.

The example setup is a **MacBook Pro** as the client and an **Ubuntu server** with the RTX 4090. You write code on the Mac, and the model runs on the server.

## What runs where

```mermaid
flowchart LR
  subgraph mac["MacBook Pro (client)"]
    launcher["claude-local.sh"] --> cc["Claude Code<br/>+ your project files"]
    cc --> tunnel["SSH tunnel<br/>localhost:4000"]
  end
  subgraph ubuntu["Ubuntu server (RTX 4090)"]
    litellm["LiteLLM in Docker<br/>port 4000"] --> llama["llama-server<br/>port 8080"]
    llama --> hw["GPU + CPU"]
  end
  tunnel -->|encrypted| litellm
```

| Order | Script | Run it on | When |
| --- | --- | --- | --- |
| 1 | [`build.sh`](#1-buildsh) | 🖥️ Ubuntu server | Once |
| 2 | [`benchmark.sh`](#2-benchmarksh-optional) | 🖥️ Ubuntu server | Optional |
| 3 | [`start.sh`](#3-startsh) | 🖥️ Ubuntu server | Each time you need the model |
| 4 | [`claude-local.sh`](#4-claude-localsh) | 💻 MacBook Pro | Each coding session |
| 5 | [`stop.sh`](#5-stopsh) | 🖥️ Ubuntu server | When you are done |

Only `claude-local.sh` runs on the Mac. The others need Linux, and the build and model need the NVIDIA GPU.

**Where your code lives:** your project stays on the Mac. Claude Code reads and edits files and runs commands there. The server receives only what Claude Code sends to the model, which includes the contents of files it reads.

## Before you start

| Machine | Needs |
| --- | --- |
| 🖥️ Ubuntu server | The [requirements](../README.md#requirements), Docker, an SSH server and this repository |
| 💻 MacBook Pro | [Claude Code](https://code.claude.com/docs/en/setup), SSH access to the server and this repository |

Clone the repository on **both** machines:

```bash
git clone https://github.com/karelbecerra/local-agentic-coding-stack.git
cd local-agentic-coding-stack
```

The Mac needs only the launcher. Do not build llama.cpp or download the model there.

In the commands below, replace `user@ubuntu-server` with your own login. From the Mac, connect to the server with:

```bash
ssh user@ubuntu-server
```

## 1. `build.sh`

**🖥️ Run on: Ubuntu server, once**

```bash
./scripts/build.sh
```

What it does:

1. Clones llama.cpp into `engine/`.
2. Checks out the benchmarked commit, `1d2869c6e`.
3. Compiles it with GCC 12 and CUDA for the RTX 4090.

The programs end up in `engine/build-native/bin/`. To rebuild, delete the old copy first with `rm -rf engine`.

**Next:** [download the model](../README.md#step-4-download-the-model) on the server.

## 2. `benchmark.sh` (optional)

**🖥️ Run on: Ubuntu server, with the model server stopped**

```bash
./scripts/benchmark.sh
```

It measures the 80B model's:

- generation speed at different context depths
- prompt processing speed
- performance with 8 to 32 CPU threads

Results are printed to the terminal. The prompt tests alone take more than 20 minutes on the reference hardware. You can compare your numbers with the [published results](../benchmarks/).

## 3. `start.sh`

**🖥️ Run on: Ubuntu server**

The first time, [create your keys](../README.md#step-1-create-your-keys) in `.env`. Then load them and start the model:

```bash
set -a; source .env; set +a
./scripts/start.sh model=qwen80B context=128 host=0.0.0.0
```

| Option | Values | Default |
| --- | --- | --- |
| `model` | `qwen80B`, `qwen27B` | `qwen80B` |
| `context` | `32`, `64`, `100`, `128`, `256` (× 1024 tokens) | `128` |
| `host` | Address to listen on | `127.0.0.1` |
| `port` | Port to listen on | `8080` |

What it does:

1. Picks the CPU/GPU split and cache type for the chosen context.
2. Checks that the program and model exist and that no server is already running.
3. Starts `llama-server` in the background, so you can close the SSH session.
4. Writes `llama-server.log` and `llama-server.pid` in the repository folder.

`host=0.0.0.0` lets the LiteLLM container reach the model. It also opens port 8080 on every network interface, so [restrict it with a firewall](../README.md#step-3-start-the-model-for-docker-access). The Mac never connects to port 8080 directly.

Check that the model is ready:

```bash
curl http://localhost:8080/health
```

**Next:** still on the server, [start LiteLLM](../README.md#step-4-start-litellm). If the container already exists but is stopped, run `docker start litellm`.

## 4. `claude-local.sh`

**💻 Run on: MacBook Pro**

**Terminal 1:** open the tunnel and leave it running.

```bash
ssh -N -L 4000:localhost:4000 user@ubuntu-server
```

It prints nothing while it works. It makes the server's LiteLLM available at `localhost:4000` on the Mac.

**Terminal 2:** check the connection, then launch Claude Code from your project.

```bash
curl http://localhost:4000/health/liveliness

export LITELLM_URL="http://localhost:4000"
export LITELLM_KEY="<LITELLM_KEY from the server's .env>"

cd ~/my-project
~/local-agentic-coding-stack/scripts/claude-local.sh
```

Change the last path if you cloned the repository somewhere else.

What it does:

1. Points Claude Code at LiteLLM instead of the Anthropic API.
2. Selects the local model, `agent-local-qwen`, for the main agent and subagents.
3. Sets the context limits for 128K and a 15-minute timeout for long prompts.
4. Starts `claude` in the current folder and passes along any arguments you add.

For example, to run a single prompt:

```bash
~/local-agentic-coding-stack/scripts/claude-local.sh -p "Explain this project"
```

These settings apply only to that session. Running plain `claude` still uses your normal account.

The Mac needs only `LITELLM_KEY`. Keep `LLAMA_API_KEY` on the server. If other people will connect, give each one a [virtual key](../README.md#use-a-virtual-key) instead of the master key.

## 5. `stop.sh`

**🖥️ Run on: Ubuntu server**

```bash
./scripts/stop.sh
```

What it does:

1. Reads the process ID from `llama-server.pid`.
2. Confirms that the process really is this repository's `llama-server`.
3. Asks it to shut down and waits up to 30 seconds.

This frees the GPU memory. To stop LiteLLM as well, run `docker stop litellm`. On the Mac, press `Ctrl+C` in Terminal 1 to close the tunnel.

## Daily use

Once everything is set up, a normal day looks like this:

| Step | Machine | Command |
| --- | --- | --- |
| 1 | 💻 Mac | `ssh user@ubuntu-server` |
| 2 | 🖥️ Ubuntu | `cd ~/local-agentic-coding-stack` |
| 3 | 🖥️ Ubuntu | `set -a; source .env; set +a` |
| 4 | 🖥️ Ubuntu | `./scripts/start.sh model=qwen80B context=128 host=0.0.0.0` |
| 5 | 🖥️ Ubuntu | `docker start litellm`, then `exit` |
| 6 | 💻 Mac, terminal 1 | `ssh -N -L 4000:localhost:4000 user@ubuntu-server` |
| 7 | 💻 Mac, terminal 2 | Export `LITELLM_URL` and `LITELLM_KEY`, then run `claude-local.sh` from your project |
| 8 | 🖥️ Ubuntu, when done | `./scripts/stop.sh` and `docker stop litellm` |

If something fails, see [Troubleshooting](../README.md#troubleshooting).
