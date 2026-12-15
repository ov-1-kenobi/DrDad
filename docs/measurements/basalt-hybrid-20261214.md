# Hybrid (Basalt) measurements - T78.9 and T78.10

Status: T78.9 MEASURED 2026-12-14 (owner's console line, pasted). T78.10 PARTIAL: only the `/health` JSON
is read so far; the two restarts (a) and (b) are still the owner's to run.

## Machine and versions

- Machine: per `docs/SOURCES.md` `## Measured on` (one NVIDIA RTX 5080 16 GB, 62 GB system memory, Windows 11).
- Basalt v0.7.3, model `qwen4`, `ctx=65536`, `kv=nvfp4`, `spec=8`, started by the owner; 127.0.0.1:8080.
- Claude Code 2.1.335. Kit 0.66.1 (installed copy). `dad doctor`: mode `Hybrid (Basalt)`, basalt install /
  draft URL / `/health` all OK, 0 fail, 5 warn (none about Basalt).

## T78.9 - `local_generate` against a running Basalt

Prompt (fixed): "Write a PowerShell function Get-Square that takes an integer and returns its square. Output only the code."

Reply prefix: `[LOCAL DRAFT from qwen4 - verify before use]`

First lines of the draft:

```powershell
function Get-Square {
    param (
        [int]$Number
    )
    return $Number * $Number
}
```

Server line for this request (owner's console, the last `done` line):

`s1 done  pp=44/0c 1.2s  tg=35 275.6t/s acc=74% dl=4.4  ttft=1.3s  end=stop  hit=88.0%  pcie=0.0%`

- Tokens per second through `local_generate`: 275.6 t/s (35 generated tokens, cold prompt, ttft 1.3 s).
  Short reply, so one sample; the earlier curl record measured 328-367 t/s on longer warm runs.
- Thinking was off (`reasoning_effort: none`): no `thinking budget` line was logged for this request. The
  233.5 t/s line above it in the log is the plain curl completion of the handoff, not this request.
- Error: none.

## T78.10 - the three questions

(a) Config-file `fit-max-tokens` alone (no CLI flag), `output cap <n>` line: NOT YET MEASURED (owner restarts Basalt).

(b) Generated config outside the Basalt folder, absolute pack path, full printed command: NOT YET MEASURED.

(c) `GET http://127.0.0.1:8080/health` once loaded, verbatim:

```json
{"status": "ok", "max_context": 65536, "model": "qwen4", "images": false, "api_key": false, "loaded": true, "loading": false, "service": "basalt", "percent": null, "swap": null}
```

The T78.7 stub answers `{"status":"ok","max_context":65536,"model":"qwen4","images":false,"api_key":false,"loaded":true}`. The real
JSON has four more fields (`loading`, `service`, `percent`, `swap`); the wiring read only the stub's fields, so
nothing breaks. An Open question names the difference once T78.10 is signed off.
