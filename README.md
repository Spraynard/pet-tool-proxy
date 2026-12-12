# pet-tool-proxy

A plugin that gives the [MiniCPM Desk Pet](https://github.com/OpenBMB/MiniCPM-Desk-Pet)'s local
model tool calls, without modifying the app.

> **Unofficial.** This is an independent community project, not affiliated with or endorsed by
> OpenBMB or the MiniCPM Desk Pet project. It contains none of the app's code: it works only
> through the app's `MINICPM_LLAMA_SERVER` launch variable and local HTTP. Tested with
> MiniCPM Desk Pet 0.10.0; an app update that changes those internals may break it.

The pet's gateway starts whatever `$MINICPM_LLAMA_SERVER` points at in place of its bundled
`llama-server`. `bin/llama-server` is that stand-in:
1. It starts the real llama-server on a private port.
2. It listens on the port the gateway asked for and passes everything through.
3. For real chat turns it adds tools and runs the call → result → answer loop.

The gateway only ever receives a plain streamed answer, so the app needs no changes.

## Tools

| Tool | What it does | Needs |
|---|---|---|
| `set_mood(mood)` | happy / surprised / oops / tidy / proud: plays a pet animation ~2.5 s after the reply | nothing |
| `body_check()` | battery, CPU load, busiest processes, free memory, heat, uptime, local time | nothing |
| `whats_on_screen()` | text from the front window (skips the pet itself) via `bin/screen-ocr` (Vision framework) | Screen Recording permission for MiniCPM Desk Pet |
| `recall(query, date?)` | keyword search over your notes folder, top 3 files | `notes_dir` in config |
| `ask_big_brain(question)` | asks a larger model on any OpenAI-compatible server | `big_brain_url` + `big_brain_model` in config |

Tools whose requirements aren't configured aren't offered to the model at all.

Which requests get tools:
- Only streaming `/v1/chat/completions` requests asking for at least 200 tokens. Real chats
  ask for 768 or more; the narrator (50), intent classifier (16) and warmup (1) pass through
  untouched.
- With the app's bundled llama-server (b9371), tools are switched off for MiniCPM models,
  because that build mangles their XML tool calls. A newer llama.cpp (build 12970+) parses
  them: set `real_llama_server` to use one.

When thinking is on in the pet, each tool use shows in the thinking pane as `[🔧 name args]`.

## Requirements

- macOS, MiniCPM Desk Pet 0.10.x
- Python 3.9+ (`/usr/bin/python3` from the Xcode Command Line Tools works)
- `swiftc` (Xcode or the Command Line Tools) to build the screen reader
- A model whose tool calls llama.cpp can parse. Nemotron-3.5-Bolt-E2B works well; MiniCPM5-1B
  parses on newer builds but chains unrelated tools.

## Install

```sh
./install.sh   # builds bin/screen-ocr, creates config.json, sets MINICPM_LLAMA_SERVER now and at login
```

Then quit and reopen MiniCPM Desk Pet. The first `whats_on_screen` call needs **System
Settings › Privacy & Security › Screen Recording** turned on for *MiniCPM Desk Pet*.

## Uninstall

```sh
./uninstall.sh   # then quit and reopen the pet
```

## Configuration

Settings are read from `config.json` next to `pet_tool_proxy.py` (git-ignored; start from
`config.example.json`), or from the file named by `$PET_PROXY_CONFIG`. An environment
variable with the same meaning overrides the file.

| Key | Env var | Default |
|---|---|---|
| `real_llama_server` | `PET_REAL_LLAMA_SERVER` | the app's own `llama-server`, found next to the gateway |
| `real_llama_server_prefix` | `PET_REAL_LLAMA_SERVER_PREFIX` | none (e.g. `["serve"]` for a multi-command `llama` binary) |
| `notes_dir` | `PET_NOTES_DIR` | unset, so `recall` is off |
| `notes_globs` | `PET_NOTES_GLOBS` (space-separated) | `["**/*.md"]` |
| `big_brain_url` | `PET_BIG_BRAIN_URL` | unset, so `ask_big_brain` is off |
| `big_brain_model` | `PET_BIG_BRAIN_MODEL` | unset |
| `tools_skip_models` | `PET_TOOLS_SKIP_MODELS` | `(?i)minicpm` with the bundled server, otherwise none (regex on the model file name) |
| `tools_min_tokens` | `PET_TOOLS_MIN_TOKENS` | `200` |
| `mood_delay` | `PET_MOOD_DELAY` | `2.5` seconds |
| `log_file` | `PET_PROXY_LOG` | `~/Library/Logs/pet-tool-proxy.log` (every tool call and a preview of its result) |
| `pid_file` | `PET_PROXY_PIDFILE` | `~/.cache/pet-tool-proxy/llama-server.pid` |
| — | `PET_PYTHON` | first of `/usr/local/bin`, `/opt/homebrew/bin`, `/usr/bin` `python3` |

Apply a config or code change without restarting the pet, by having the gateway reload the
current model:

```sh
curl -X POST localhost:18765/api/load-model -H 'Content-Type: application/json' \
     -d '{"path":"<the model .gguf the pet is using>"}'
```

## Notes
- Stdlib-only Python, run isolated (`-I`).
- Shutdown: SIGTERM from the gateway, the gateway disappearing, or llama-server exiting all
  stop both processes. An orphaned llama-server left by a hard kill is cleaned up on the
  next start (via `pid_file`).
- Text from the screen and from notes reaches the model as data. The only thing the tools
  can change is the pet's animation, so a prompt injected through that text can't do any
  damage. Keep it that way when adding tools: a tool that writes or sends anything should
  not share a turn with tools that read untrusted text.

## License

MIT; see [LICENSE](LICENSE). MiniCPM Desk Pet itself is AGPL-3.0 and is not included here.
