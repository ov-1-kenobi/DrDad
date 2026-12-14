# Basalt spike - the owner's procedure (one session, by hand)

Status: RUN 2026-12-13 / 2026-12-14. The record is `docs/measurements/basalt-20261214.md` (it lists where
v0.7.3 differed from this procedure: no `doctor`, no `uv sync`, `--fit-max-tokens` needed); the contract
is C12 in `docs/DESIGN.md`. Written 2026-12-13 in `/design`; kept as written below.

Machine: one NVIDIA RTX 5080 16 GB, 62 GB system memory, Windows 11 (R65 (h)).

Every step is the OWNER's act at a console. An agent installs nothing, downloads no pack and changes no
driver or registry setting. The install's backend stays Cloud: the Claude Code half below uses process
environment variables in ONE terminal and writes no settings file.

Facts are cited to `docs/SOURCES.md` ids. A line marked DERIVED or UNSOURCED is a starting guess: if it
fails, write down what worked - that is a result.

## 0. Before you start (5 min)

- Driver: an NVIDIA driver of the R580 branch or newer; no Windows minimum is published, use a current
  one [S039].
- cuBLAS 13: `cublas64_13.dll` and `cublasLt64_13.dll` in a `PATH` directory, from the CUDA 13 toolkit or
  its cuBLAS package [S039]. `basalt doctor` says so if it is missing.
- uv installed (it brings a Python 3.12+ when the machine has none) [S039].
- Disk: about 27 GiB free for the pack in step 2 [S038]. RAM: experts that do not fit the card stay in
  system memory, host RAM around 11.5-13.6 GiB with the default `--ple-io direct` [S038].
- Known Windows limits [S039]: GPU and page-locked memory count against the commit charge (a load that
  cannot pin memory says how much commit was free - a larger page file lets it load); a display-attached
  GPU can hit the driver timeout (TDR) - raising `TdrDelay` is YOUR decision, the kit never touches it;
  quality is not measured on Windows.
- Nothing loaded in Ollama: `ollama ps` shows no model (UNSOURCED: standard Ollama command).

## 1. Install and check (10 min)

1. Download `basalt-vX.Y.Z-windows-x64.zip` from the releases page of github.com/jesdga95/basalt and
   unzip it [S039]. RECORD the version (`.\bin\basalt.exe --version` [S033]).
2. In that folder:
   ```
   uv sync
   .\bin\basalt.exe doctor
   ```
   `doctor` prints one line per problem with its fix [S032, S040]. RECORD its whole output.
   If it refuses the card or cannot be fixed tonight: stop here. That is a complete result ("NO").

## 2. The pack (download time depends on your line)

Two candidates for a 16 GB card [S038]. Start with A; try B only if there is time.

- **A - community STQ pack, the one targeted at 16 GB:** `Qwen4-35B-A3B-STQ-3.000bpw-16GB.basalt`,
  26.56 GiB, experts 11.39 GiB of VRAM plus about 4.5 GiB fixed overhead before the KV cache. It is
  published by a third party (`florian862-art/Qwen4-35B-A3B-STQ-Basalt` on Hugging Face), not by the
  Basalt author - your call whether to use it.
  ```
  hf download florian862-art/Qwen4-35B-A3B-STQ-Basalt Qwen4-35B-A3B-STQ-3.000bpw-16GB.basalt --local-dir models
  ```
  (DERIVED from the README's command for the official pack [S032].)
- **B - the official NVFP4 pack:** on 16 GB the experts that do not fit stay in RAM [S038]. Its file
  size and RAM need on a 16 GB card are NOT in any source - record them if you try it.
  ```
  hf download jesdga/Qwen4-35B-A3B-Basalt Qwen4-35B-A3B-NVFP4.basalt --local-dir models
  ```
  [S032]

## 3. Start it at the kit's context (5 min)

`basalt_config.json` in the Basalt folder. `max-context` defaults to 8192, far too small for the agent
loop; the kit's `numCtx` is 65536. Integers are strict (no `64k`) [S034].

```json
{
  "version": 2,
  "models": [{ "model": "models/Qwen4-35B-A3B-STQ-3.000bpw-16GB.basalt", "alias": "qwen4", "gpu": 0, "kv": "nvfp4", "max-context": 65536 }],
  "server": { "port": 8080 }
}
```

```
.\bin\basalt.exe serve --config basalt_config.json
```

- Defaults: `127.0.0.1:8080`, no key unless `--api-key` is given [S034]. Do not give one tonight.
- Ready when the console logs `loaded`, or `http://127.0.0.1:8080/health` shows `"loaded": true` [S032].
- A start refused for its settings exits with code 78 and names the numbers [S033]. If 65536 is
  refused: RECORD the message and the largest value it offers, then retry with `"kv": "int8"` swapped
  for `nvfp4` or the reverse, and say which ran.
- RECORD from the start log: the `kv` line, the `KV pool` line, any `experts on SSD` or `RAM floor`
  line [S033]; and from a second terminal:
  ```
  nvidia-smi --query-gpu=memory.used,memory.total --format=csv
  Invoke-RestMethod http://127.0.0.1:8080/health | ConvertTo-Json -Depth 6
  ```
  (`nvidia-smi` line UNSOURCED: standard NVIDIA tool.) Also note system RAM in use (Task Manager).

## 4. Raw speed on one fixed prompt (10 min)

The same prompt goes to Basalt and to Ollama. Thinking off on both, 512 tokens out.

Basalt [S032]:
```powershell
$p = 'Write a PowerShell function Get-Fib that returns the first N Fibonacci numbers as an array, with parameter validation and three Pester tests. Code only.'
$body = @{ model='qwen4'; messages=@(@{role='user';content=$p}); max_tokens=512; reasoning_effort='none' } | ConvertTo-Json -Depth 5
$t = Measure-Command { $r = Invoke-RestMethod -Uri 'http://127.0.0.1:8080/v1/chat/completions' -Method Post -ContentType 'application/json' -Body $body }
$t.TotalSeconds; $r.usage | ConvertTo-Json
```
RECORD: seconds, the whole `usage` object (whether it has a timing field is NOT in any source), and
the console's `done` line for the request. Run it THREE times; the second and third show the warm figure.

Ollama, with Basalt STOPPED (Ctrl+C) so the card is free - `/api/chat` returns `eval_count`,
`eval_duration`, `prompt_eval_count`, `load_duration` [S023]; `think` false [S022]:
```powershell
$body = @{ model='<your qwen4 -cc name from "ollama list">'; messages=@(@{role='user';content=$p}); stream=$false; think=$false; options=@{num_predict=512} } | ConvertTo-Json -Depth 5
$r = Invoke-RestMethod -Uri 'http://localhost:11434/api/chat' -Method Post -ContentType 'application/json' -Body $body
$r | Select-Object eval_count,eval_duration,prompt_eval_count,prompt_eval_duration,load_duration | ConvertTo-Json
ollama ps
```
(`num_predict` and `ollama ps` UNSOURCED: standard Ollama.) RECORD the five fields, the `ollama ps`
line (the GPU / CPU split), and WHICH tag the `-cc` was built from (the official
`qwen4:35b-a3b-q4_K_M` [S015], or the community upload 0.65.0 was measured on). Three runs.
Then stop Ollama's model (`ollama stop <name>`) and start Basalt again.

## 5. Claude Code drives it (15 min) - the step that decides

A NEW PowerShell terminal, in an empty scratch folder (not a real project):
```powershell
$env:ANTHROPIC_BASE_URL = 'http://127.0.0.1:8080'
$env:ANTHROPIC_AUTH_TOKEN = 'basalt-local'
$env:ANTHROPIC_SMALL_FAST_MODEL = 'qwen4'
claude --model qwen4
```
- Basalt serves `/v1/messages` and `/v1/messages/count_tokens` and aliases a doubled `/v1/v1/` [S032,
  S036, S037]. The token is a dummy: no key is required [S034].
- `--model` is passed explicitly because a user `settings.json` `ANTHROPIC_MODEL` beats the process
  variable (DESIGN R1, C4a). If Claude Code still talks to the cloud, RECORD that and what fixed it.
- RECORD the Claude Code version (`claude --version`).

In that session, three prompts, timing each with a watch:
1. **Tool round trip:** `Create hello.txt containing the word ready, then read it back and tell me its contents.`
   PASS = the file exists and the answer says `ready`.
2. **Named sub-agent:** `Use the survey-agent sub-agent to list the files in this folder and report how many there are.`
   PASS = a sub-agent ran and its answer came back. (Any installed `*-agent` will do; say which.)
3. **A second and third turn in the same session** (anything short). Basalt keeps a session's K/V by the
   `x-claude-code-session-id` header [S033], so later turns should not re-read the whole prompt. RECORD
   the console's request timing lines for turn 1 against turns 2 and 3 - this is the figure that decides
   agent-loop speed.

Sub-agents make requests beside their parent; Basalt runs ONE request at a time unless `max-running`
is raised [S033, S034]. If step 2 felt queued and there is time: add `"max-running": 2` to the model
entry, restart, repeat step 2, and RECORD the start log's memory lines again.

Close the terminal when done: the variables die with it and the install is still Cloud.

### 5b. The same three prompts against Ollama (10 min) - the like-with-like half (R66 (a), R65 (d))

Stop Basalt, then in another NEW terminal and the same scratch folder (DESIGN R1; [S020]):
```powershell
$env:ANTHROPIC_BASE_URL = 'http://localhost:11434'
$env:ANTHROPIC_AUTH_TOKEN = 'ollama'
$env:ANTHROPIC_SMALL_FAST_MODEL = '<your qwen4 -cc name>'
claude --model <your qwen4 -cc name>
```
Run prompts 1 to 3 again and RECORD the same things (PASS / FAIL, seconds, and `ollama ps` once the
model is loaded). The default rule compares these two halves.

## 6. Both servers on one card (5 min)

`local-tools` uses Ollama for embeddings and vision whatever serves the loop (R34, R67 (d)). With Basalt
loaded and idle: in any DrDad project session run one `search_datasheets` query, then
```
ollama ps
nvidia-smi --query-gpu=memory.used,memory.total --format=csv
```
RECORD both outputs and whether Basalt logged anything (a refused allocation, experts moved, a warning).
`/v1/embeddings` on Basalt answers 501 [S037]; confirm with one request if you like.

## 7. The record - fill this in and paste it back (or save as `docs/measurements/basalt-<yyyymmdd>.md`)

```
Machine: RTX 5080 16 GB, 62 GB RAM, Windows 11        Date:
Basalt version:            Driver version:            Claude Code version:
doctor: PASS | problems: <lines>
Pack: A (STQ 3.000bpw 16GB) | B (NVFP4)               File size on disk:
Config that ran: kv=        max-context=              max-running=
Start log: kv line =                                  KV pool line =
           experts-on-SSD / RAM-floor lines =
Memory after load: VRAM used =        system RAM used =        /health load.gib =
Raw speed, Basalt (3 runs): seconds =   /   /         completion tokens =         usage object = <paste>
Raw speed, Ollama (3 runs): eval_count / eval_duration =   /   /       load_duration =
           ollama ps split =                          tag the -cc was built from =
Claude Code -> Basalt: connected yes/no               what it took, if not the commands above:
  1 tool round trip: PASS | FAIL (what happened)      seconds:
  2 named sub-agent (<which>): PASS | FAIL            seconds:
  3 turn 1 vs turns 2-3 timing lines: <paste>
  max-running 2 tried: yes/no                         result:
Claude Code -> Ollama (5b): 1 tool: PASS | FAIL   s:      2 sub-agent: PASS | FAIL   s:      3 turns: <paste>
Both servers: VRAM with embed loaded =                Basalt warnings:
Anything that surprised you:
Your verdict: WORKS | WORKS-WITH-LIMITS <which> | NO - <reason>
```
