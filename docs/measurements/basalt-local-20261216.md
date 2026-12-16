# Local (Basalt) session record - 2026-12-16 (DRAFT, owner to confirm)

Source: the owner's run in `D:\scratch\basalttest` (a `/proto` pass building "PhotoWall", a single-file
.NET image-wall site), Claude Code 2.1.335 on model alias `qwen4` via the Local (Basalt) install. Logs:
`basalttestrun.log`, `reporting.log`; transcripts under `C:\Users\ov_1_\.claude\projects\D--scratch-basalttest\`.
Figures below were computed from the session JSONL on 2026-12-16 (no Basalt `pp=` / tokens-per-second
lines were captured - the server console was not logged). Not a signed-off T79.8 / T79.10 record.

## What ran (T79.8 evidence)
- One session `856b6e0c`, 2026-12-16 19:27:49Z -> 19:47:31Z (about 20 min), 154 API calls.
- Tool calls that round-tripped: Bash 76, Write 30, Edit 7, Read 6, AskUserQuestion 1 (no failures
  attributable to the backend; the failed calls were environment: no Windows Python, a wrong `cd`).
- Outcome: the project built, 16/16 tests passed, the site served and accepted an upload, the single-file
  exe ran alone in an empty folder, `dad proto-check` printed `proto-check OK (not committed)` (no git repo).
  The owner judged the result "valid" and the website "decent".
- NOT covered: no kit SUB-AGENT ran (0 Task/Agent tool calls), so T79.8's "an unpinned sub-agent completes
  one unit on Basalt" half is still open.

## Tokens (the spend measurement)
| Metric | Session 856b6e0c | Follow-up 218037a3 (spend question) |
|---|---|---|
| API calls | 154 | 23 |
| Input | 177,891 | 25,484 |
| Output | 136,011 | 7,994 |
| Cache read | 7,113,503 | 466,923 |
| Cache write | 0 | 0 |
- Model id in the transcript: `qwen4` for all calls; no price exists, so no USD figure (usd stays null).
- Tokens per second: NOT measured (about 136k output tokens in about 20 min wall-clock is an upper-bound
  average of roughly 110 t/s including tool time; not a decode speed).

## Context (T79.10 evidence)
- Largest single-call context (input + cache read): 65,456 tokens, against the 65,536 window.
- Claude Code compacted the conversation twice ("Conversation compacted" in the log); the session carried on
  and finished. So at the 65536 mark Claude Code compacts and Basalt did not error in this run.
- NOT recorded: what Basalt itself answered near the limit (the `pp=` lines), because its console was not kept.

## Gaps and findings
- Re-run with Basalt's console redirected to a file if tokens/s and `pp=` lines are wanted.
- `dad proto-check` took its project from the shell cwd (`publish/`) after a `cd`; it then reported "NO BUILD
  COMMAND" until CLAUDE.md's `Build:`/`Test:` lines were bullets (`- Build:`). Model-made; worth a hint in the
  /proto template if it recurs.
- The model tried to write memory to `C:\Users\ov_1\...` (wrong user dir, EPERM) before finding `ov_1_`.
