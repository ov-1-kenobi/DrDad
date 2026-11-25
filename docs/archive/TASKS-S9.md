# Archived tasks - story S9
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T9.1 - Ship dad-gates-log.ps1 (append + query) implementing contract C3   [research]   (Story S9)
- **Goal:** Ship one small, reusable helper script (`dad-gates-log.ps1`) that appends a gate-decision line
  or queries the log, implementing the location/schema/append/query contract ALREADY PINNED in
  `docs/DESIGN.md` C3 - so T9.2/T9.3 each make one mechanical call instead of four scripts each improvising
  their own log format.
- **Touches:** `dad-gates-log.ps1` (new), `dad-gates-log.cmd` (new)
- **Do:**
  1. **File location (per C3a):** `grades/gates-log.jsonl`, resolved under whatever `-ProjectDir` the caller
     passes. This file is TRACKED BY GIT and committed like any other evidence artifact - it is NOT
     `.claude\` runtime state and NOT under `docs/`. Create `grades\` if missing.
  2. **Line schema (per C3b):** one compact JSON object per line, UTF-8 no BOM, LF. SEVEN fields, ALL
     REQUIRED and always present (empty string when not applicable, so a consumer never tests for a missing
     key): `v` (int, currently `1`), `ts` (UTC, MILLISECOND precision, `yyyy-MM-ddTHH:mm:ss.fffZ`),
     `gate` (short id), `decision` (`allow` or `block` - no `warn` member), `tool`, `reason`, `session`.
     Emit the keys in that order. Read C3b's table directly for each field's meaning; do not re-derive it.
  3. **Reason pipeline (per C3a), in this EXACT order:** collapse whitespace -> REDACT using
     `scan-secrets.ps1`'s OWN patterns, replacing each match with `[REDACTED]` -> truncate to 300 chars.
     Redaction lives HERE, on the single write path, so there is no unredacted path (C3 invariant ii) and
     one definition of "secret" stays in the kit (R20); callers pass their raw reason. This is load-bearing
     because the file is COMMITTED: `install-hooks.ps1:73` installs a pre-commit hook running
     `scan-secrets.ps1 -Staged -Quiet` that BLOCKS the commit on a finding, so an un-redacted credential
     quoted inside a blocked command line would block `close-unit.ps1`'s own commit.
  4. **Append mode (per C3c, revised 2026-09-29):** `New-Object System.IO.FileStream($path,
     [IO.FileMode]::OpenOrCreate, [System.Security.AccessControl.FileSystemRights]::AppendData,
     [IO.FileShare]::ReadWrite, 4096, [IO.FileOptions]::None)` (NOT `FileMode.Append`) and ONE `Write` of the complete UTF-8 line
     INCLUDING its trailing LF. Do NOT use `[System.IO.File]::AppendAllText` - C3c rejects it BY NAME: it
     opens `FileShare.Read`, so a concurrent writer (`dad watch` in another terminal, a subagent's hook,
     `close-unit.ps1` running while a Stop hook fires) takes a sharing violation, the blanket try/catch
     swallows it, and THE LINE IS SILENTLY LOST. On a sharing violation, retry a BOUNDED 3 attempts at
     40 / 80 / 160 ms with jitter, then give up, swallow, and `exit 0`, still failing OPEN. If `-ProjectDir`
     does not exist, do nothing and exit 0 (logging must NEVER become a new reason a gate's own block
     fails). Wrap the whole body in try/catch that swallows every error and exits 0.
  5. **INVARIANT to carry into the code as a comment (C3c):** one line must be UNDER 4096 BYTES. That is
     what makes step 3's 300-char truncation LOAD-BEARING rather than cosmetic - it is what keeps the
     single-write atomicity argument true, and it may not be raised without revisiting C3c.
  6. **Query mode (per C3e):** signature
     `-ProjectDir <dir> -Query [-Gate <id>] [-Decision <allow|block>] [-Since <datetime>] [-Last <n>] [-Count]`,
     filters composing with AND. There is NO `-FilterGate` - `-Gate` is the append value in append mode and
     the FILTER in query mode. stdout is VERBATIM JSONL and nothing else: one matching line per matching
     line, unmodified. Every human-facing note (for example "no gate log yet") goes to STDERR. `-Count`
     prints a bare integer, and prints `0` for a missing or empty log. ALWAYS `exit 0`. `-Query` reads the
     CURRENT file only (C3d has no automatic roll, so there are no `.1` generations to chain). Parsing with
     `ConvertFrom-Json` is fine here - this is a diagnostic path, not the hot per-tool-call path, so
     `dad-loopguard.ps1`'s regex-only stdin convention does not apply.
  7. Full param set: `[CmdletBinding()] param([string]$ProjectDir=".", [string]$Gate="", [string]$Decision="",
     [string]$Tool="", [string]$Reason="", [string]$Session="", [switch]$Query, [datetime]$Since,
     [int]$Last, [switch]$Count)`.
  8. Create `dad-gates-log.cmd` as a one-line wrapper mirroring every other kit script's `.cmd` (see
     `ratchet.cmd`): `powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0dad-gates-log.ps1" %*`.
- **Acceptance:** running
  `dad-gates-log.ps1 -ProjectDir <fresh sandbox dir> -Gate loop-guard -Decision block -Tool Bash -Reason "test block" -Session s1`
  creates `<sandbox>\grades\gates-log.jsonl` containing exactly one line that `ConvertFrom-Json` parses with
  ALL SEVEN C3b keys present (`v`=1, `ts` matching `^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$`, `gate`,
  `decision`, `tool`, `reason`, `session`); a second call with a different `-Gate` appends a SECOND line;
  `-Query -Gate loop-guard` prints ONLY the `loop-guard` line(s) and nothing else on stdout;
  `-Query -Count` against a fresh sandbox with no log prints the bare integer `0` on stdout with the
  "no gate log yet" note on STDERR, and exits 0. C3a's worked reason example must reproduce: a raw reason of
  `curl   -H "Authorization: Bearer <a real-looking token literal>"   https://api.example.com/v1/x` lands in
  the file as `curl -H "Authorization: Bearer [REDACTED]" https://api.example.com/v1/x`.
- **Depends on:** none
- **Refs:** `docs/DESIGN.md` C3a (location + reason pipeline), C3b (seven-field schema), C3c (append
  semantics + the 4096-byte invariant), C3e (query contract). S9 (Data/interfaces: "A new structured log
  file (one line per gate decision: timestamp, gate id, tool, reason, session)").
- **Context:** READ `docs/DESIGN.md` `## Contracts` `### C3` DIRECTLY (C3a, C3b, C3c, C3e) before writing
  this script and do NOT re-derive any of it. An earlier draft of this task pinned its own provisional
  schema in its own body (a `.claude\dad-gates-log.jsonl` location, five fields, second-precision
  timestamps, `AppendAllText`, a `-FilterGate` query switch); C3 SUPERSEDES that draft in four named places
  and every one of them is now wrong. `dad-loopguard.ps1`/`dad-guard.ps1`/`ratchet.ps1` all already fail
  open on their own bugs (read their header comments) - this helper must be at least as forgiving, per C3's
  invariant (i): logging NEVER changes a gate's own verdict or exit code.

### [x] T9.5 - MEASURE whether Claude Code's PreToolUse payload carries `cwd` (C3f prerequisite, BLOCKS T9.2)   [research]   (Story S9)
- **Goal:** Settle, by MEASUREMENT against the installed Claude Code binary, whether the real `PreToolUse`
  hook payload carries a `cwd` field - because T9.2's loop-guard writer resolves the project from `cwd` and
  skips the append when it is empty, so if the field is absent the loop guard NEVER logs, every test still
  passes, and the log looks clean.
- **Touches:** `docs/DESIGN.md` is NOT edited by this task (it is LOCKED-by-convention during /build) -
  record the measured table in the completion record / grade card for this task and hand it to `/design`
  for a C3f amendment if the answer is NO.
- **Do:**
  1. Stamp `claude --version` and record the exact string. A measurement without a version stamp is not a
     measurement (R37c) - vendor documentation is a starting hypothesis, not a source of truth.
  2. Capture a REAL `PreToolUse` payload from the installed binary (not a hand-written fixture, not a doc
     example): the simplest route is a temporary hook registration that dumps raw stdin verbatim to a file,
     triggered by one ordinary tool call, then removed.
  3. Record the result in C2b's MEASURED-TABLE style: one row per field, with columns for field name,
     present (yes/no), and the observed value shape. At minimum cover `session_id`, `tool_name`,
     `tool_input` and `cwd` - the first three are what `dad-loopguard.ps1:300` already extracts, so their
     presence is the control that proves the capture is a real payload.
  4. State the VERDICT in one line: `cwd` present -> T9.2 proceeds exactly as written. `cwd` ABSENT ->
     STOP and route to `/design`: C3f deliberately does NOT pre-decide the fallback ("a machine-level log,
     or resolving the project another way - a NEW decision to be taken then"). Do not invent a fallback
     inside T9.2.
- **Acceptance:** a measured table exists recording, against a stamped `claude --version`, whether the real
  `PreToolUse` payload carries `cwd`, with `session_id`/`tool_name`/`tool_input` observed present in the
  same capture as the control - and a one-line verdict stating either "T9.2 proceeds" or "fallback is a new
  /design decision".
- **Depends on:** T9.1
- **Refs:** `docs/DESIGN.md` C3f ("PREREQUISITE MEASUREMENT (blocks T9.2)"); C2b (the measured-table style
  this reuses); R37c (vendor docs are a hypothesis, not a source of truth).
- **Context:** READ `docs/DESIGN.md` C3f directly. Its own words: "`dad-loopguard.ps1` has never read `cwd`
  - it extracts only `session_id`, `tool_name` and `tool_input` (`dad-loopguard.ps1:300`) - T9.2 proposes
  adding a `cwd` regex and SKIPPING the log call when it comes back empty, and T9.4's tests supply `cwd`
  themselves. If the real payload does not carry `cwd`, the loop guard never logs, every test still passes,
  and the log looks clean. That is C2c's trap wearing a third hat." This task is placed immediately after
  T9.1 in FILE ORDER (not id order) so `doc-stats`' naive next-unchecked pointer reaches it before T9.2.

### [x] T9.2 - Wire the loop guard's and dad-guard's Stop-hook blocks into the gate log   [research]   (Story S9)
- **Goal:** `dad-loopguard.ps1` and `dad-guard.ps1`'s Stop hook each write to that project's
  `grades/gates-log.jsonl` via T9.1's helper - ONE `allow` "armed" line on the session's first invocation,
  then a `block` line on every block (S9 AC1, gates `loop-guard` and `dad-guard-stop`).
- **Touches:** `dad-loopguard.ps1`, `dad-guard.ps1`
- **Do:**
  1. **dad-loopguard.ps1:** add one more regex extraction to hook mode, alongside the existing `tool_name`/
     `session_id` regexes (~lines 296-306): `"cwd"\s*:\s*"([^"]*)"` - this script has NEVER read `cwd`
     (`dad-loopguard.ps1:300` extracts only `session_id`, `tool_name`, `tool_input`). **Do not start this
     task until T9.5 has MEASURED that the real payload actually carries `cwd`** - C3f makes that
     measurement a hard prerequisite, and if it comes back absent the fallback is a new `/design` decision,
     not something to invent here. At each of the three existing block exit points in hook mode - the shared
     `if ($reason) { [Console]::Error.WriteLine($reason); exit 2 }` after `Test-Command`, for both the
     shell-command branch (~line 317) and the non-shell-tool branch (~line 322); and the spiral block
     (~line 327) - call, immediately BEFORE that `exit 2`, and only when `$cwd` was actually extracted:
     ```
     & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "dad-gates-log.ps1") -ProjectDir $cwd -Gate "loop-guard" -Decision "block" -Tool $toolName -Reason $reason -Session $sessionId 2>$null | Out-Null
     ```
     (substitute `$spiral` for `$reason` at the spiral exit point). If `$cwd` was empty/missing, SKIP the
     log call entirely rather than erroring - this hook must stay fail-open no matter what. Do NOT add a log
     call to the `-Check`/`-Bench` self-test paths - those are diagnostics, not real gate events, and would
     pollute a real project's log with test data.
  2. **dad-loopguard.ps1 ARMED HEARTBEAT (per C3b):** on the session's FIRST hook invocation, write ONE
     `allow` line with `-Reason "armed"` before the normal streak logic. This costs no new state: C3b notes
     that `dad-loopguard.ps1:44` ALREADY keeps per-session streak state under `$env:TEMP\dad-loopguard`, so
     "no state file exists for this session id yet" IS the first-call signal - one extra branch, no new
     file. Shape:
     ```
     & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "dad-gates-log.ps1") -ProjectDir $cwd -Gate "loop-guard" -Decision "allow" -Tool "" -Reason "armed" -Session $sessionId 2>$null | Out-Null
     ```
  3. **dad-guard.ps1:** hook mode already parses the full payload via `$hook = $raw | ConvertFrom-Json`
     (~line 68) and already resolves `$proj` from `$hook.cwd`; capture `$hook.session_id` into a
     script-scope `$sessionId` variable alongside the existing `$sessionStart` capture. Inside
     `Block($reason)` (~lines 48-57), immediately before its `exit 2`, and ONLY when running in real hook
     mode (guard on `-not $Check` - a `-Check` run, including `gates-smoke`'s own T8.4 provocation, is a
     diagnostic/test invocation and must not pollute a real project's log with test data), call the helper
     with `-Gate "dad-guard-stop" -Decision "block" -Tool "" -Reason $reason -Session $sessionId`.
  4. **dad-guard.ps1 ARMED HEARTBEAT (per C3b):** on the session's FIRST Stop (not merely the first
     invocation), write ONE `allow` line with `-Reason "armed"`, same `-Gate "dad-guard-stop"`, `-Tool ""`.
     Derive "first Stop for this session" from state the script already keeps per session rather than
     adding a new state file.
- **Acceptance:** (a) forcing 4 identical consecutive `dad-loopguard.ps1` hook calls whose payload includes
  a real `cwd` leaves that dir's `grades\gates-log.jsonl` holding exactly TWO lines - one
  `{"gate":"loop-guard","decision":"allow",...,"reason":"armed"}` from the 1st call and one
  `{"gate":"loop-guard","decision":"block",...}` from the blocking (4th) call - and no `allow` line from
  calls 2 or 3; (b) running `dad-guard.ps1` in real hook mode (stdin JSON with `stop_hook_active` false, a
  `cwd` pointing at a fixture with uncommitted code and no `.dad-verified` stamp) leaves that fixture's
  `grades\gates-log.jsonl` holding a `"gate":"dad-guard-stop"` `"decision":"allow"` armed line and a
  `"decision":"block"` line (S9 AC1).
- **Depends on:** T9.1, T9.5
- **Refs:** `docs/DESIGN.md` C3b (the per-gate allow/block table and the armed-heartbeat rule), C3a (the
  `grades/gates-log.jsonl` location), C3f (the `cwd` prerequisite measurement that blocks this task);
  S9 (AC1); R32 (names the PreToolUse loop-guard hook this task instruments - the guard's own block
  BEHAVIOR is unchanged, only a log append is added alongside its existing `exit 2`); R22 (pins
  `dad-guard.ps1` as the Stop-hook mechanism this task instruments the same way).
- **Context:** READ `docs/DESIGN.md` C3b directly for WHY the `allow` heartbeat exists and do not re-derive
  it: a deny-only log cannot distinguish "no violations this week" from "the hook was never wired", which
  is the exact confusion R38 exists to end, and it also leaves S9's AC2 (DENY-ONLY filtering) unsatisfiable
  with no `decision` field. Logging EVERY evaluation was REJECTED on measured grounds - `dad-loopguard.ps1`
  runs before every tool call and already rejects a ~500ms full JSON parse - so the pinned middle is:
  one armed line per session, then every block. Both hooks fail OPEN by design (their own header comments
  say so); the log call is wrapped inside T9.1's own try/catch, so a bad path or a permissions error inside
  `dad-gates-log.ps1` cannot propagate back into either hook's exit code (C3 invariant i). Callers pass the
  RAW reason - redaction is T9.1's job on the single write path (C3a), so do not redact here and do not
  truncate here. `dad-loopguard.ps1` parses stdin with regexes rather than `ConvertFrom-Json`, deliberately,
  so the new `cwd` extraction must follow that same fast, regex-only style.

### [x] T9.3 - Wire ratchet's shrink-refusal and close-unit's other refusal paths into the gate log   [research]   (Story S9)
- **Goal:** `ratchet.ps1` and `close-unit.ps1` each write to that project's `grades/gates-log.jsonl` via
  T9.1's helper on EVERY invocation - `allow` on a clean pass/clean close, `block` on a shrink refusal or
  per refusal site (S9 AC1, gates `ratchet` and `close-unit-refusal`).
- **Touches:** `ratchet.ps1`, `close-unit.ps1`
- **Do:**
  1. **ratchet.ps1 - block path:** it already resolves `$proj` from its own `-ProjectDir` param (~line 46)
     and has no session/tool concept - it runs as a plain subprocess, invoked either by a human directly or
     by `close-unit.ps1` (~line 380). At its own shrink-detection exit point, immediately BEFORE the final
     `exit 1` (~line 231, after the "`$($drops.Count) THING(S) SHRANK`" report), call:
     ```
     & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "dad-gates-log.ps1") -ProjectDir $proj -Gate "ratchet" -Decision "block" -Tool "" -Reason (($drops | ForEach-Object { "$($_.what): $($_.was)->$($_.now)" }) -join "; ") -Session "" 2>$null | Out-Null
     ```
     Put this call HERE, inside `ratchet.ps1` itself - NOT duplicated inside `close-unit.ps1` - so exactly
     one line is written whether `ratchet.ps1` runs standalone or as the subprocess `close-unit.ps1` already
     invokes; do not add a second log call for this same event in `close-unit.ps1`.
  2. **ratchet.ps1 - allow path (per C3b: `ratchet` logs EVERY invocation):** on a clean pass (no drops),
     write one `-Decision "allow"` line whose `-Reason` names the surface it just measured, matching C3b's
     worked example shape: `no shrink (tests 61, stories 14, tasks 40)`.
  3. **close-unit.ps1 - block paths:** it already resolves `$proj` (~line 38) and likewise has no
     session/tool concept (invoked directly, never via a Claude Code hook). Add one
     `-Decision "block"` log call at EACH of these existing `exit 1` refusal sites (all already print a
     `Write-Host` explaining the refusal - pass that message, or a short summary of it, as `-Reason`), all
     under gate id `"close-unit-refusal"`: no build command found (~lines 250-253), build failed
     (~lines 270-280), tests failed / zero tests / no evidence tests ran (~lines 305-321), committing under
     the wrong id (~lines 363-368), id not found in TASKS.md/STORIES.md (~lines 436-437), and the final
     aggregate check `if ($problems.Count -gt 0) { ...; exit 1 }` (~line 588). Example call shape (adapt
     `-Reason` per site):
     ```
     & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "dad-gates-log.ps1") -ProjectDir $proj -Gate "close-unit-refusal" -Decision "block" -Tool "" -Reason "<this site's refusal message>" -Session "" 2>$null | Out-Null
     ```
  4. **close-unit.ps1 - allow path (per C3b: `close-unit-refusal` logs EVERY invocation):** on a clean
     close, write one `-Decision "allow"` line naming the unit that closed (for example
     `clean close: T9.3`).
- **Acceptance:** (a) running `ratchet.ps1 -ProjectDir <fixture whose test/story/task count shrank vs its
  recorded baseline>` appends a `{"gate":"ratchet","decision":"block",...}` line to that fixture's
  `grades\gates-log.jsonl`, and a CLEAN `ratchet.ps1` run against a non-shrinking fixture appends a
  `{"gate":"ratchet","decision":"allow",...}` line instead; (b) running `close-unit.ps1` against a fixture
  that trips any one of the refusal sites listed above (e.g. a failing build) appends a
  `{"gate":"close-unit-refusal","decision":"block",...}` line, and a clean close appends a
  `"decision":"allow"` line (S9 AC1).
- **Depends on:** T9.1
- **Refs:** `docs/DESIGN.md` C3b (the per-gate table: `ratchet` and `close-unit-refusal` both log EVERY
  invocation, allow and block - unlike the two hook gates, which log one armed line then every block),
  C3a (the `grades/gates-log.jsonl` location and the reason pipeline); S9 (AC1); R28 (pins `ratchet.ps1`,
  enforced by `close-unit`, as the mechanism that refuses a shrinking verification surface - this task
  instruments its existing refusal, does not change it); R18 (pins `close-unit.ps1`'s own "exits non-zero
  if any step did not happen" mechanical-close-out mechanism, which is exactly what every refusal site
  listed above already implements).
- **Context:** READ `docs/DESIGN.md` C3a and C3b directly; do not re-derive the schema. Neither script has
  a Claude Code session id or a "tool" concept available to it - both are invoked as plain PowerShell
  subprocesses (by a human, or by another script), never as a hook - so both always pass `-Tool ""` and
  `-Session ""`, which C3b explicitly allows (every field is always present, empty string when not
  applicable). Pass the RAW refusal text as `-Reason` and do NOT redact or truncate it here: C3a puts the
  collapse -> redact -> truncate(300) pipeline inside `dad-gates-log.ps1` so there is exactly one
  definition of "secret" in the kit (R20) and no unredacted path (C3 invariant ii). That matters most for
  THIS task, because `close-unit.ps1`'s refusal messages and `ratchet.ps1`'s drop list can quote real
  command lines, the log is COMMITTED (C3a), and an unredacted credential in it would make
  `close-unit.ps1`'s own `git commit` fail the pre-commit secret scan.

### [x] T9.4 - test-kit.ps1 Test-Case: the gate log actually gets written and is queryable   (Story S9)
- **Goal:** The full validation gate mechanically proves the structured log from T9.1/T9.2/T9.3 actually
  gets written by real gate events (not just by calling the helper directly) and is queryable by gate id,
  covering S9's AC1 and AC2 end to end.
- **Touches:** `test-kit.ps1`
- **Do:**
  1. Add a Test-Case that calls `dad-gates-log.ps1` directly against a fresh sandbox dir with each of the
     four gate ids (`loop-guard`, `ratchet`, `dad-guard-stop`, `close-unit-refusal`) and asserts
     `grades\gates-log.jsonl` ends up with 4 lines, each parseable as JSON with ALL SEVEN C3b keys present
     (`v`/`ts`/`gate`/`decision`/`tool`/`reason`/`session`), `v` equal to `1`, and `ts` matching
     millisecond precision `^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$` (AC1's "structured,
     machine-readable line").
  2. In the same or a following case, run `dad-gates-log.ps1 -Query -Gate loop-guard` against that same
     sandbox (there is NO `-FilterGate` - C3e drops it and makes `-Gate` the filter in query mode) and
     assert stdout contains ONLY the `loop-guard` line, none of the other 3, and no prose (AC2 -
     "queryable... without hand-parsing console output or prose"). Add sibling assertions for
     `-Query -Decision block` and `-Query -Count` (bare integer), and assert that against a fresh sandbox
     with NO log, `-Query -Count` prints `0` on stdout with the "no gate log yet" note on STDERR.
  3. Add C3c's CONCURRENCY case verbatim: start two `dad-gates-log` appends within the same 5 ms window
     against one sandbox - one `ratchet` block, one `loop-guard` block. Assert the file contains EXACTLY 2
     lines, each independently parseable by `ConvertFrom-Json` with all seven C3b keys. Do NOT assert their
     ORDER (C3c leaves it unspecified). The failures this case exists to catch are: 1 line (one writer's
     line lost), or 2 lines one of which is a truncated fragment of the other.
  4. Assert C3c's INVARIANT: every line written by the suite is under 4096 bytes, and a deliberately huge
     `-Reason` still produces a line under that bound (proving the 300-char truncation is doing the work).
  5. Assert C3a's REDACTION: append a reason containing a realistic credential literal and assert the line
     that lands contains `[REDACTED]` and does NOT contain the literal. This is the assertion that keeps
     `close-unit.ps1`'s own `git commit` from being refused by the pre-commit secret scanner.
  6. Extend the EXISTING loop-guard Test-Case (`test-kit.ps1:2883-2955`) with a `"cwd"` field pointed at its
     own sandbox and assert BOTH the `"decision":"allow"` `"reason":"armed"` line from the 1st call and the
     `"decision":"block"` line after the 4th (blocking) call land in that sandbox's `grades\gates-log.jsonl`
     - proving T9.2's real wiring and its heartbeat, not just T9.1's helper called in isolation.
  7. Extend the EXISTING shrink-refusal Test-Case (`test-kit.ps1:1815-1851`) and the EXISTING dad-guard
     Test-Case (`test-kit.ps1:3716-3733`) the same way: after the expected refusal/block, assert a
     `ratchet` (or `close-unit-refusal`) / `dad-guard-stop` line with `"decision":"block"` landed in that
     fixture's log, and that the clean-pass runs in those same fixtures produced `"decision":"allow"` lines
     - proving T9.3's real wiring including its every-invocation allow lines.
  8. Do not assert anything about `grade-trends.ps1`/`/retro` actually reading this log - AC3 only requires
     that the log CAN be read as a data source, satisfied by it being a plain, documented JSONL file at a
     fixed path; no `grade-trends.ps1` code change is in scope for this story (C3's Out-of-scope says so
     explicitly).
- **Acceptance:** `test-kit.ps1` contains this new/extended Test-Case coverage; running the full validation
  gate (`test-kit.ps1`) prints `0 failed`.
- **Depends on:** T9.1, T9.2, T9.3
- **Refs:** `docs/DESIGN.md` C3b (seven keys, ms timestamps, the allow/block table), C3c (the two-writer
  concurrency worked example - it IS this task's test case, and the 4096-byte invariant), C3e (query
  parameters and machine-clean stdout), C3a (redaction); S9 (AC1, AC2, AC3).
- **Context:** READ `docs/DESIGN.md` C3c's worked example directly - it was written AS a `test-kit.ps1`
  assertion, so implement it as stated rather than paraphrasing it. `test-kit.ps1`'s existing loop-guard
  (`:2883-2955`), shrink-refusal (`:1815-1851`), and dad-guard (`:3716-3733`) Test-Cases already build the
  exact fixtures/payloads these gates need to actually fire - extend them rather than building new fixtures
  from scratch, the same "reuse a proven shape" convention T8.2/T8.3/T8.4 already followed for their own
  gate provocations.

### [x] T9.6 - Genesis record + predecessor discovery on a fresh gate log (C3d)   (Story S9)
- **Goal:** When `dad-gates-log.ps1` creates `grades/gates-log.jsonl` because none exists, its FIRST line is
  a genesis record that names whatever prior history it can find - so a reader can always tell a complete
  history from a continuation after a human manually rolls the log.
- **Touches:** `dad-gates-log.ps1`
- **Do:**
  1. In the append path, detect "the log file did not exist and I am about to create it". Before writing
     the caller's line, write a GENESIS RECORD as the file's first line.
  2. The genesis record is a NORMAL JSONL line, NOT a comment header: same seven C3b fields,
     `gate: "gates-log"`, `decision: "allow"`, `tool: ""`, `session: ""`. This is deliberate - C3e pins
     stdout as VERBATIM JSONL, and a `#` preamble would break every `ConvertFrom-Json` consumer on the very
     first line of the file.
  3. **Predecessor discovery needs no stored state:** scan `grades/` for other `gates-log*.jsonl` files and
     name the NEWEST one in the `reason`, with its LINE COUNT and DATE SPAN. If there is none, say so
     plainly. A genesis record is written on ANY fresh log, INCLUDING a brand-new project.
  4. Write NO rotation code of any kind. Per C3d the log NEVER rolls itself: nothing in the kit renames,
     trims or truncates it. For a COMMITTED file a size-triggered roll bounds the working tree but NOT the
     repository - git keeps every blob - so the roll's benefit evaporates while its cost remains. Rolling
     is a HUMAN renaming the file (convention: `grades/gates-log-<yyyy-MM-dd>.jsonl`).
- **Acceptance:** C3d's two worked examples reproduce verbatim in shape. (a) In a sandbox where
  `grades/gates-log-2026-04-02.jsonl` exists with 12,481 lines spanning 2026-04-02..2026-09-29, the first
  append creates `grades/gates-log.jsonl` whose FIRST line is
  `{"v":1,"ts":"...","gate":"gates-log","decision":"allow","tool":"","reason":"log created; prior history in grades/gates-log-2026-04-02.jsonl (12,481 lines, 2026-04-02..2026-09-29)","session":""}`.
  (b) In a brand-new sandbox with nothing to find, the same code writes
  `..."reason":"log created; no prior history found - this log begins here"...`. In both cases the caller's
  own line follows as line 2, and `-Query` output remains parseable JSONL from line 1.
- **Depends on:** T9.1
- **Refs:** `docs/DESIGN.md` C3d (genesis record, predecessor discovery, NO automatic rotation, and the two
  verbatim worked examples); C3b (the seven fields the genesis line also carries); C3e (why it is a normal
  JSONL line and not a comment header). `dad-doctor`'s half of C3d (size / line count / newest-entry age
  with a WARN past 5 MB) is T13.2, where it satisfies Story S13's AC4.
- **Context:** READ `docs/DESIGN.md` C3d directly and do not re-derive it - both genesis forms are written
  out verbatim there. C3d also records that the gate log is NOT a ratcheted surface (R28): a deliberate
  human roll must never read as a SHRINK, which is exactly what T9.7's first assertion protects.

### [x] T9.7 - test-kit assertions that two adjacent globs stay narrow (C3a)   (Story S9)
- **Goal:** Turn two facts that are true today only BY ACCIDENT into guarantees, with one `test-kit.ps1`
  assertion each - so a later widening of either glob cannot silently break the gate log or the gates.
- **Touches:** `test-kit.ps1`
- **Do:**
  1. Add a `Test-Case` asserting `ratchet.ps1`'s grade-card byte total keeps its NARROW
     `-Filter *_GRADE.md` (at `ratchet.ps1:88`), so `gates-log.jsonl` is NOT part of `gradeBytes`. State
     the reason in the failure message: widening that filter to all of `grades/` would make a deliberate
     manual roll (C3d) read as a SHRINK and REFUSE the next close (R28).
  2. Add a `Test-Case` asserting `dad-guard.ps1:153` keeps `.jsonl` OUT of its `$codeExt` list (it lists
     `.json` but NOT `.jsonl`, and matching is on `GetExtension`, so `.jsonl` can never match). State the
     reason in the failure message: adding `.jsonl` would create a feedback loop in which the Stop hook
     blocks on the log line it just wrote, on the very turn it reports.
  3. Keep both assertions static/mechanical (the same shape as this file's other prompt-content and
     script-content checks) and ASCII-only.
- **Acceptance:** `test-kit.ps1` contains both cases; both PASS against the current, unmodified
  `ratchet.ps1`/`dad-guard.ps1`; and each is demonstrated to FAIL if its glob is widened (broaden
  `ratchet.ps1:88`'s filter to `*.md`, or add `.jsonl` to `dad-guard.ps1:153`'s `$codeExt`). The full
  validation gate still prints `0 failed`.
- **Depends on:** none
- **Refs:** `docs/DESIGN.md` C3a, "Two adjacent globs that are safe today only by ACCIDENT - neither may be
  widened", which ends "Both facts carry a `test-kit.ps1` assertion, so the accident becomes a guarantee" -
  this task is that sentence; C3d (why the ratchet filter matters: a manual roll must not read as a
  shrink); R28 (the shrink-refusal mechanism); R22 (the Stop hook whose `$codeExt` list the second
  assertion pins).
- **Context:** READ `docs/DESIGN.md` C3a directly. Both globs are CORRECT as the code stands today - this
  task adds no production change at all, only the two assertions that keep them correct. It therefore has
  no dependency on the rest of S9 and can land at any point in the story.

