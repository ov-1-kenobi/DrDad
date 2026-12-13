# S033 - Basalt docs/running.md - Running the server (jesdga95/basalt, branch main)

- Title: Running the server - start-up and /health, concurrent requests and the KV pool, session
  affinity, the page on its own port, conversations on disk, memory floors
- Publisher: the jesdga95/basalt repository on GitHub (MIT)
- URL: https://raw.githubusercontent.com/jesdga95/basalt/main/docs/running.md
- Fetched: 2026-12-13
- Published: undated. The page carries no date or version; read from branch `main` on 2026-12-13.
- Capture note: EXCERPT. The sections reproduced below are verbatim (ASCII rendering: a middle dot
  became `|`); the sections on the console log, the stats page and its metrics, parked-conversation
  page-locking, sleep and wake, lending VRAM, the flight recorder, vision and video are omitted.
  The full page is at the URL above.
- Captured for: Q4 of the 2026-12-12 topic (Basalt's server: which listener serves the Anthropic
  paths, /health, what the context costs in memory, how slots share the KV pool).

---

# Running the server

Settings: [configuration](configuration/index.md). Diagnostic flags: `bin/basalt --help`. The engine version: `bin/basalt --version`. Several models: [models and the router](configuration/models.md).

## Start-up

The page is up at once and the model loads behind it. The top bar reads the model name and its state in one line (`| Ready`, `| 42%` while it loads, `| Offline`); choosing a model in the picker loads it, and each model's row there has a power icon to load or unload it and a sleep icon to sleep or wake it; a refused load or unload shows its error in the bar. `/health` and `/metrics`
show the load: `load.percent` and `load.gib`, the GiB placed so far in one figure over every byte the model loads (a card, a second card, RAM, an n-gram table kept in RAM with `ple-io ram`). With [`--health-loading 503`](configuration/index.md), `/health` answers 503 with `progress`, `message` and `Retry-After` while a load runs, for a proxy in front that takes any 200 as ready. A failed start-up load ends the server. Requests wait during a load and get a 503 if it fails.

A start refused for its settings (a KV floor, the context or the slots do not fit) exits with code 78, and the server does not
retry it: the same flags would be refused again. Any other failed start of a later load (a load from the picker, a swap, a
restart after the engine died) is retried after 15 s: once with several models configured, twice with one.

## Concurrent requests

A model of several slots runs one request at a time unless `--max-running N` (config `"max-running"`) asks for more, up to its most
slots (64): vLLM's `max_num_seqs`. `--max-running 1` is the same as leaving it out. It makes the N slots from its KV pool while the pool still holds one conversation of the whole
`--max-context`, on one card or several alike, and admits a request when the pool backs its prompt; further requests wait in arrival
order. A start pays for the N it is given: the batch windows and the slots' shared buffers are sized for N slots' rows, so 8 slots
reserve less than 64 and one slot reserves least (the start log's expert cache or KV pool line is larger by what that leaves). One long agent session can hold most of the pool while short requests run beside it, and a
lone request reaches the whole context as a single slot does; the start log's `KV pool` line states the pool's size and the positions
it holds. When the pool runs short, idle conversations move to the conversation cache first (the longest idle first), then a new request
waits for a running one to end, and a running slot that cannot grow is preempted (its cells go to RAM and come back as they were).
`--kv-pool` (config `"kv-pool"`) sets how much of the pool is held from start. `on` (the default) grows and shrinks the pool with its
conversations. `--kv-pool N` (a count of tokens: `300000`, `300k` or `1M`; k is x1000, M is x1000000) allocates the KV of N tokens at start
and holds it until exit, a floor: above N the pool grows and shrinks as with `on`, never below N. `--kv-pool full` holds everything the
pool could need, `--max-running` x `--max-context`, all allocated at start and never trimmed: no slot waits for room or parks, at N times the
KV, and the process's VRAM stays flat. `--max-context` still caps every conversation, whatever N is. A start whose floor does not fit is
refused with the numbers and the largest N that does (with that N the start runs). A floor held from start is VRAM the expert tier does not get:
a small one fits the room the tier leaves for prompts and caches and changes nothing else, a larger one makes the tier smaller (the
start log says by how much). Qwen4 and Qwen3.8-Flash-Next hold the floor at the end of the start, once the expert cache is placed: a floor
that fits the VRAM left free beside the cache changes nothing else, a larger one takes the cache's last slots, as the conversations it
stands for would (the start log says how many), and one that does not fit is refused there.

[... one paragraph on bitwise identity of batched output omitted ...]

GLM and ERNIE run one slot and take no slot flag. Every slot can reach the whole `--max-context`; a request longer than that is refused
with a 400 that names the length.

[... paragraphs on slot checkpoints and RAM parking omitted ...]

### Session affinity

With several slots, a request that names its session goes to the slot that session's conversation sits in, so the next turn continues
the K/V already there. The session is the first of these headers that is set, then the request body's `session_id`: `x-llm-flow-id`,
`x-claude-code-session-id`, `x-session-id`, `x-session-affinity`, `x-grok-conv-id`, `x-grok-session-id`. A request with none picks a
slot by the longest shared prefix, then the least recently used. A session may hold several slots: a client may send one session id for a
session and its parallel subagents (Claude Code's `x-claude-code-session-id`, OpenCode's `X-Session-Id` and `x-session-affinity`, which
name the parent session), and each conversation keeps the slot its K/V is in. A request that continues none of the session's own slots
takes an unowned one first; with every slot owned, the session's own least recently used one comes before another session's.

### Prompts beside decoding slots

A prompt of up to 16,384 tokens is read at once, and the slots wait a few seconds. A longer one is read beside them, on its own thread,
while the slots keep decoding. A short request that arrives meanwhile goes first at the end of the current chunk.

[... remainder of this section omitted ...]

## The console log

[... the console-log legend omitted, except the `kv` line below ...]

The `kv` line gives the session state (KV cache and recurrent state) each card backs. A model whose slots hold their whole
context from the start prints its size and tokens. A model whose KV grows with the conversations prints `elastic`:

```
[server] kv       0.1/10.6GiB cuda0 elastic slots=16 ceiling=936960
```

- `0.1/10.6GiB`: what is backed now, over the ceiling: the most the card backs for all slots together before a request is
  refused. The engine states it once everything is loaded, from what the card can really give: the free VRAM above the
  reserve and what it takes from the expert cache down to its floor. It is never the slots' whole contexts added up.
- `ceiling`: the tokens all slots hold together at that ceiling, the value `/v1/status` gives as
  `context.elastic_kv_ceiling` and keeps current as other allocations take or free VRAM. A slot's first conversation also
  backs the slot's own state, so conversations spread over many slots hold somewhat fewer tokens than one long one.
- DeepSeek's line states the caches of one whole conversation.

[... the `done` line, request timing fields, engine log and the stats page omitted ...]

## The page on its own port: `--web-port`

`--web-port N` puts the page on a listener of its own (`--web-host`, default `127.0.0.1`), so the APIs
can be published (a tunnel, `--host 0.0.0.0`) while the page stays on this PC. The page's port serves the page, `/web/*`,
the fonts, `/api-monitor`, `/status`, the page's data (`/api/state/stream`, `/api/logs`, `/api/monitor`, the chat's docs routes) and
the model controls (`/load`, `/unload`, `/sleep`, `/wake`, `/v1/load`, `/v1/unload`, `/models/load`, `/models/unload`,
`/v1/vram`, `/v1/trace`, `/api/pricing`, `/api/totals-reset`). `--port` serves everything else: `/v1/*`, the Anthropic
paths, Kobold, the tokenizer routes, `/metrics`, `/props`, `/slots`. Each answers 404 for the other's routes;
`/health` and `/api/health` answer on both. `--api-key` guards both as on one port: the page loads without it, its data
needs it. The chat, Salty and the Benchmark call `--port` at the host the browser opened the page by (or at `--host` when
that is one address other than `--web-host`), and the API port lets the page in through CORS without a `--cors-origin`.
`--open` opens the page's port. A port in use stops the start, naming its flag, and so do `--web-port` equal to `--port`
and `--web-host` without `--web-port`.

## Conversations on disk: `--conversation-cache-disk-mib`

Off at 0. With a budget, conversations of at least 8,192 tokens are written to `conversations` in the model's cache folder when they leave
RAM, a session, or at exit. Only the system prompt's and the last three turns' states are stored. Files are bound to the model and settings
they were made with, and checked by hash; a bad file is deleted. The folder is capped by the budget (least recently used first), and a
write always leaves 4 GiB of the volume free. After a restart, a prompt that starts with a stored conversation reads it back.
A model that goes to sleep writes its conversations first.

A conversation is whole in RAM on its way to the disk, from its copy off the card until its files are written, and again when it is
read back. `--conversation-cache-disk-queue-mib` (default 4096, about 350K tokens of Qwen4-35B-A3B with int8 KV) is the most RAM the conversations on their way to the disk hold at
one time; one larger than that is not stored. Raise it for a longer context (a million tokens of Qwen4-35B-A3B with int8 KV are about
12 GiB), or lower it to keep that RAM free. It is a ceiling, not a reservation: a conversation is copied only while that much RAM is
free above `conversation-cache-min-free-mib`, and the RAM is given back once the files are written. A conversation larger than the
whole budget is not stored either. The log says so when the queue or the budget (it names the setting), the RAM or the volume keeps a
conversation off the disk.

[... the Flash-Next disk-tier paragraph and the sections on sleep, lending VRAM and the flight recorder omitted ...]

## Memory floors

Basalt refuses settings that would leave the machine without memory, and never shrinks what you asked for:

- `--vram-reserve-mib` below 256 is raised to 256 on Windows and WSL2 (128 on Linux), and the start log says so: less free VRAM makes the driver page GPU memory.
- `--ram-reserve-mib` (default 2048) is the RAM left free for the rest of the system. The engine allocates its host buffers
  first, or holds their RAM when it page-locks them later; the expert tiers then take the free RAM less the reserve and less
  the driver's tracking of the pages they pin (`RAM floor ...` in the start log). Flash-Next's copy and top-up also leave 2 GiB beside the reserve
  for the host memory the engine takes after they read the free RAM (CUDA graphs, the first request), so the free RAM settles
  above the guard, not on it. When some experts stay in the file, the
  tiers also leave the OS file cache they are read through a floor: one prompt chunk's file reads and two layers' share of
  those experts, at least 4 GiB, and never more than the RAM the experts are short of. Programs left idle beside a small reserve may be swapped out.
- While serving, the RAM guard holds the reserve: below it, it parks conversations to disk or drops them. A request waits up to 30 s
  for RAM to return; when it stays low through a whole wait, the next requests start without waiting until it is back above
  the reserve. A running request stops with an error only when RAM is critical (under 1 GiB free, or half the reserve when smaller,
  or below the reserve under memory pressure: on Linux, tasks stalling on memory per `/proc/pressure/memory`; on Windows,
  which keeps no such reading, below the reserve for 10 s straight). The stop names what grew since the engine was ready:
  other programs, or the engine's own RAM (then lower `--resident-budget-gib`). `--ram-reserve-mib 0` turns the guard off.
- Experts on the SSD give one warning, the same for every model: `N experts on SSD (X GiB) | free X GiB RAM`. The console
  repeats it and the stats page adds an SSD tier and turns its Experts heading amber.
- The disk tier keeps its floor a GiB above the reserve.
- `--resident-budget-gib` that would leave less than the floor is refused with the largest safe value.

[... the rest of this section and the sections on vision and video omitted ...]
