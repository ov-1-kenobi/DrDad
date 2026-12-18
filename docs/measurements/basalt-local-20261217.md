# Local (Basalt) session record - 2026-12-17 (confirmed by the owner 2026-12-18 as T79.8 evidence)

- **Date / machine:** 2026-12-17, `Angus-00`, Microsoft Windows 11 Pro (NT 10.0.26300.0),
  NVIDIA GeForce RTX 5080 16 GB, .NET SDK 10.0.202, Node v24.18.0, ollama 0.40.22 on :11434.
- **Basalt:** v0.7.3 at `d:\Tools\basalt\basalt-v0.7.3-windows-x64`, base URL `http://127.0.0.1:8080`,
  `ANTHROPIC_MODEL` = `ANTHROPIC_SMALL_FAST_MODEL` = `qwen4` (`dad doctor` basalt section, all OK).
- **Claude Code:** 2.1.335.
- **Kit:** DrDad 0.66.3 at `D:\Tools\DrDad` (junction to `D:\Tools\DrDad-v0.66.3`).
- **Install line (kit README:209):** `powershell -ExecutionPolicy Bypass -File .\install.ps1`
- **Owner confirmation (2026-12-18):** accepted as T79.8 evidence; the install line is plain `install.ps1` (not `-LocalBasalt`), so Result 1 and 2 measure the kit sub-agents against Basalt, not the `-LocalBasalt` wiring itself.
- **Source session:** the owner's `/build` run in `D:\scratch\pokerTest` (blackjack SVG table,
  ASP.NET Core + SignalR + vanilla JS), scope "ollama is running and can read images, use it in
  local basalt mode". Transcript under `C:\Users\ov_1_\.claude\projects\D--scratch-pokerTest\`.

## Result 1 (PASS) - /build loop carried a task and a story to close on Basalt
- Unit T3.7 (human gate) closed at `4b5e674`; story S3 graded **A** (card `grades/S3_GRADE.md`),
  hygiene pass clean, closed at `6c9a113 "S3: S3 polish"` via `dad close-unit -Id S3 -RequireGrade`.
- `dotnet build`: 0 warnings, 0 errors. `dotnet test`: 33/33 passed (re-verified by the orchestrator
  before the story close; no CONTRADICTED findings).
- The owner verified the live cycle in the browser: refresh -> felt green; server killed -> dim +
  dealer bubble immediately; server restarted -> auto-reconnect, bubble cleared, no manual reload.

## Result 2 (FAIL) - sub-agents could not read images; a self-consistent stub masked a real P1
- The Basalt API server was started **without image input**, so any ui-agent `describe_image` /
  image-Read call died with API Error 400 ("this server was started without image input (--vision)").
  Two poisoned agents could not be resumed (permanent API Error 400); fresh agents had to be spawned.
  The scope phrase "ollama is running and can read images" held only for ollama's own
  `describe_image` tool, not for the Basalt loop's image path.
- P1 escaped every test: ui-agent's retry-policy fix used `nextAttemptDelayInMilliseconds`, but the
  vendored SignalR client calls `nextRetryDelayInMilliseconds` and treats a missing method as a
  caught throw -> null -> permanent give-up. The node harness validated the stub's own contract, so
  it PASSed; only the owner's eyes on the live page caught it. Lesson: stub-backed tests prove
  self-consistency, not the external contract - read the real client before wiring a callback name.

## Errors seen
- API Error 400 on image reads (above) - x2, unrecoverable per-agent.
- MSB3027 during hygiene build: `bin\Debug\net10.0\PokerTest.exe` locked by a stale server process
  (PID 39048); hygiene killed it and rebuilt clean. A dev server left running blocks later builds.
- Wrong-retry-method P1 (above), fixed by renaming to the client's real callback + a harness that
  mimics the client's try/catch semantics; regression proof: harness FAILs on the pre-fix copy.

## Server lines
- Basalt console was not logged in this session, so no `pp=` / tokens-per-second lines were
  captured (same gap as `basalt-local-20261216.md`).
- The pokerTest app server logged normally (startup, client connect/disconnect on :8989); its one
  unexplained exit (code 1, no exception in the log) turned out to be the hygiene agent killing the
  process that held the build lock, not a crash. Exported to `D:\scratch\pokerTest\run.log`
  (both server runs' console captures, from the Claude Code background-task outputs). The Basalt
  server itself (PID 61964, :8080) was started in a console nobody redirected - still no `pp=` lines.