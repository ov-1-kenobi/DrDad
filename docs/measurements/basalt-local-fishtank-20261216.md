# Local (Basalt) session record with the server console - 2026-12-16 (DRAFT, owner to confirm)

Source: the owner's run in `D:\scratch\fishtanktest` (a `/proto` + `/site` pass building "Fishtank", an undersea
fish tank site), Claude Code 2.1.335 on model alias `qwen4` via the Local (Basalt) install. Logs copied there:
`S8081testrun.log` (the Basalt server console, UTF-16), `fishtestrun.log` (the Claude Code terminal),
`power.csv` (the GPU power sampler's `power.draw [W]` column). Transcript:
`C:\Users\ov_1_\.claude\projects\D--scratch-fishtanktest\d7e05a5a-....jsonl` (2026-12-16 23:27Z -> 23:52Z, about 25 min).
Figures were computed on 2026-12-16 from those files. Not a signed-off T79.8 / T79.10 record - it is the
re-run `basalt-local-20261216.md` asked for ("Re-run with Basalt's console redirected to a file").

## Server (from the console log)
- Pack loaded: `qwen4`, kv=nvfp4, ctx=65536, spec=8; 14.1 GiB placed (cuda0 12.1 GiB + ram 2.0 GiB) in 6.9 s;
  thinking budget and output cap are set per request (first 33652 / 44890, last 3135 / 4201: "answer-room auto").
- 127 request-done lines: 95 `end=stop`, 9 `end=length`, 22 `end=error`, 1 other.
- Decode speed (104 requests that decoded): min 143.1, median 276.6, max 480.0 t/s. Prompt cache hit 93-98% on the
  long turns. `pcie=0.0%` throughout (experts did not route over PCIe).

## The context limit (T79.10 evidence)
- Largest prompt Basalt accepted: 65,420 tokens (window 65,536).
- Claude Code auto-compacted 5 times (pre-compaction size 65,704 / 65,719 / 67,222 / 65,938 / 47,529) and the user
  compacted once by hand (65,717). So compaction triggers AT the window, not before it; the window is crossed
  often enough that the server refuses.
- Basalt refused 22 requests. Exact text, seen with prompts of 58,222 - 66,787 tokens:
  `engine reported request exceeds the context window: prompt (65652 tokens) leaves no room to answer in the context (65536); requests are never truncated`
  (the `pp=` on the matching done line differs from the quoted prompt size; the cause is not established).
- 9 requests ended `end=length` at 60-65k prompt (the answer ran out of room, e.g. tg=108 at pp=65420).
- The session finished and the site was built; the refusals cost retries, not the run.

## Claude Code side
- One API error reached the session as text: `API Error: 400 this server was started without image input
  (--vision), so it cannot read images` (the model tried to read a screenshot; Basalt printed `images=off`).
- Agent tool: 2 calls with a description ("Run /site for Fishtank"); the one with a `subagent_type` named `claude`
  (the catch-all, not a kit agent). So T79.8's "an unpinned KIT sub-agent completes one unit" is still open.

## Power (the nvidia log)
- `power.csv`: 436 samples, average 84.9 W, minimum 19.8 W, maximum 316.3 W. The sampling interval is not in the
  file, so no energy figure is derived.

## Versions and the output cap (added 2026-12-17 from the owner's pasted Basalt console)
- Basalt v0.7.3 (confirmed 2026-12-17 by `.\bin\basalt.exe --version` -> `v0.7.3`), windows-x64 (install dir `d:\Tools\basalt\basalt-v0.7.3-windows-x64`), started with
  `.\bin\basalt.exe serve --config "C:\Users\ov_1_\.claude\drdad\basalt_config.json" --fit-max-tokens`;
  Claude Code 2.1.335; kit version: 0.66.3 (installed copy at `D:\Tools\DrDad`, per `dad doctor` on 2026-12-17; the repo's VERSION was 0.66.3 in progress). Doctor was run in a different project (`D:\scratch\pokerTest`), so this is the installed kit's version, not a stamp taken inside the fishtank run.
- Output cap line, first request of the first run: `thinking budget 35558 tokens, output cap 47431 (answer-room auto)`
  at pp=18097. The cap is recomputed per request as about (window - prompt - 8): pp=18097 -> 47431;
  pp=65456 -> cap 72 (thinking budget 20, `end=length`). So the cap shrinks to nothing as the prompt nears 65536.
- Largest prompt answered in the pasted console: pp=65527 (tg=1, `end=length`, a rebel-config run on `qwen4`).
- Refusal text, verbatim, same form as the spec: `engine reported request exceeds the context window: prompt (N tokens)
  leaves no room to answer in the context (65536); requests are never truncated`. N repeats at 65590 / 65589 / 65588
  many times (and 65649-72924 otherwise), so N is not a precise size; the refusal threshold is "prompt + answer room
  > 65536". Refusals come in pairs or triples (Claude Code retries the same request).
- One more server line: `warning: max tokens reached while thinking, no answer (set reasoning_budget_tokens, or start
  with --reasoning-budget-tokens)`, seen when the cap was 22 tokens.
- The later console run used a two-model config (`qwen4` + `qwen4-rebel`); `swap: qwen4 ready in 11.8 s`; the same
  window behaviour and refusal text. Not a T79.9 setting run - no reasoning-budget flag was set; this is one
  unlabelled run at the T79.8 install, so T79.10 has no second, labelled result.

## Gaps and findings
- Not recorded: wall-clock seconds per turn from Claude Code's side; the sampler's interval.
- Candidate follow-ups for the owner (none acted on): (1) a hint in the install line or `dad doctor` that Basalt
  started without `--vision` cannot serve image reads; (2) at 65536 the refusal wording is what the spec predicted
  (C12 "requests are never truncated") - T79.10 can quote it; (3) compaction fires at 65.7k+, i.e. after the
  window, because Claude Code assumes 1M for `qwen4` - the 22 refusals are the cost of that.
