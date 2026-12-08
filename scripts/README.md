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
| 1 | [`llama.cpp/build.sh`](#1-build-llamacpp) | 🖥️ Ubuntu server | Once |
| 2 | [`llama.cpp/download.sh`](#2-download-a-model) | 🖥️ Ubuntu server | Once, only for Qwen4 |
| 3 | [`benchmark.sh`](#3-benchmarksh-optional) | 🖥️ Ubuntu server | Optional |
| 4 | [`llama.cpp/start.sh`](#4-start-the-model) | 🖥️ Ubuntu server | Each time you need the model |
| 5 | [`claude-local.sh`](#5-claude-localsh) | 💻 MacBook Pro | Each coding session |
| 6 | [`llama.cpp/stop.sh`](#6-stop-the-model) | 🖥️ Ubuntu server | When you are done |

The scripts that manage the model server are in [`llama.cpp/`](llama.cpp/). Its [README](llama.cpp/README.md) covers every option, with examples and troubleshooting.

There is also an optional [`update-claude-local.sh`](#connect-directly-to-qwen4-optional), which switches the Mac launcher to Qwen4 without LiteLLM.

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

Run the server commands in Bash, from the repository root.

## 1. Build llama.cpp

**🖥️ Run on: Ubuntu server, once**

```bash
./scripts/llama.cpp/build.sh
ln -s ../engine/build-native scripts/llama.cpp/build-native
```

What it does:

1. Clones llama.cpp into `scripts/engine/`.
2. Checks out the benchmarked commit, `1d2869c6e`.
3. Compiles it with GCC 12 and CUDA for the RTX 4090.

The second command links the build to the folder where `start.sh` looks for it. To rebuild, delete the old copy first with `rm -rf scripts/engine`. The link keeps working.

Already have `engine/` and `models/` in the repository root from an earlier version? [Link to them](llama.cpp/README.md#first-time-setup) instead of starting over.

## 2. Download a model

**🖥️ Run on: Ubuntu server, once**

This guide uses the 80B model. Download it with the [Hugging Face CLI](https://huggingface.co/docs/huggingface_hub/guides/cli):

```bash
hf download unsloth/Qwen3-Coder-Next-GGUF \
  Qwen3-Coder-Next-UD-Q4_K_XL.gguf \
  --local-dir scripts/llama.cpp/models/Qwen3-Coder-Next-GGUF
```

`download.sh` gets a different model, Qwen4 35B. You need it only if you plan to use `model=qwen4`:

```bash
bash scripts/llama.cpp/download.sh
```

## 3. `benchmark.sh` (optional)

**🖥️ Run on: Ubuntu server, with the model server stopped**

This script looks for `engine/` and `models/` in the repository root. If they are not there, link them once:

```bash
ln -s scripts/engine engine
ln -s scripts/llama.cpp/models models
```

Then run it:

```bash
./scripts/benchmark.sh
```

It measures the 80B model's:

- generation speed at different context depths
- prompt processing speed
- performance with 8 to 32 CPU threads

Results are printed to the terminal. The prompt tests alone take more than 20 minutes on the reference hardware. You can compare your numbers with the [published results](../benchmarks/).

## 4. Start the model

**🖥️ Run on: Ubuntu server**

The first time, [create your keys](../README.md#step-1-create-your-keys) in `.env`. Then load them and start the model:

```bash
set -a; source .env; set +a
./scripts/llama.cpp/start.sh model=qwen80B context=128 host=0.0.0.0
```

What it does:

1. Picks the memory settings for the chosen model and context.
2. Checks that the program and model exist and that no server is already running.
3. Starts `llama-server` in the background, so you can close the SSH session.
4. Writes `llama-server.log` and `llama-server.pid` in `scripts/llama.cpp/`.

You can also change the port, the number of CPU threads and the model. See [all options and examples](llama.cpp/README.md#start-the-server).

> [!WARNING]
> `host=0.0.0.0` lets the LiteLLM container reach the model, but it also opens port 8080 on every network interface. The script does not check for an API key, so **always load `.env` first** and restrict the port with a firewall. If you use `ufw`, [allow Docker through](../README.md#troubleshooting).

The Mac never connects to port 8080 directly.

Check that the model is ready:

```bash
curl http://localhost:8080/health
```

**Next:** still on the server, [start LiteLLM](../README.md#step-4-start-litellm). If the container already exists but is stopped, run `docker start litellm`.

## 5. `claude-local.sh`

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

### Connect directly to Qwen4 (optional)

`update-claude-local.sh` sets up a different launcher that skips LiteLLM and talks straight to `llama-server` on port 8000.

> [!IMPORTANT]
> It **overwrites `claude-local.sh`** and installs a copy as `~/.local/bin/claude-local`. To get the LiteLLM version back, run `git checkout -- scripts/claude-local.sh`.

1. On the server, stop any running model, then start Qwen4 on port 8000. The launcher sends a placeholder key, so start the server without one:

   ```bash
   env -u LLAMA_API_KEY ./scripts/llama.cpp/start.sh model=qwen4 port=8000
   ```

   Do not add `host=0.0.0.0` here, because there is no key to protect the server.

2. On the Mac, open a tunnel and leave it running:

   ```bash
   ssh -N -L 8000:localhost:8000 user@ubuntu-server
   ```

3. In a second Mac terminal, install the launcher once, then run it from your project:

   ```bash
   ~/local-agentic-coding-stack/scripts/update-claude-local.sh
   cd ~/my-project
   ~/.local/bin/claude-local
   ```

## 6. Stop the model

**🖥️ Run on: Ubuntu server**

```bash
./scripts/llama.cpp/stop.sh
```

What it does:

1. Reads the process ID from `scripts/llama.cpp/llama-server.pid`.
2. Confirms that the process is a `llama-server`.
3. Asks it to shut down, and forces it to stop after 30 seconds.

This frees the GPU memory. To stop LiteLLM as well, run `docker stop litellm`. On the Mac, press `Ctrl+C` in Terminal 1 to close the tunnel.

## Daily use

Once everything is set up, a normal day looks like this:

| Step | Machine | Command |
| --- | --- | --- |
| 1 | 💻 Mac | `ssh user@ubuntu-server` |
| 2 | 🖥️ Ubuntu | `cd ~/local-agentic-coding-stack` |
| 3 | 🖥️ Ubuntu | `set -a; source .env; set +a` |
| 4 | 🖥️ Ubuntu | `./scripts/llama.cpp/start.sh model=qwen80B context=128 host=0.0.0.0` |
| 5 | 🖥️ Ubuntu | `docker start litellm`, then `exit` |
| 6 | 💻 Mac, terminal 1 | `ssh -N -L 4000:localhost:4000 user@ubuntu-server` |
| 7 | 💻 Mac, terminal 2 | Export `LITELLM_URL` and `LITELLM_KEY`, then run `claude-local.sh` from your project |
| 8 | 🖥️ Ubuntu, when done | `./scripts/llama.cpp/stop.sh` and `docker stop litellm` |

If something fails, check the [model server troubleshooting](llama.cpp/README.md#troubleshooting) first, then the [general one](../README.md#troubleshooting) for LiteLLM and Claude Code.
