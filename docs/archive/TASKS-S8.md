# Archived tasks - story S8
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T8.1 - dad-gates-smoke command skeleton + report/exit-code contract   (Story S8)
- **Goal:** Create the standalone `dad-gates-smoke.ps1` command (+ `dad-gates-smoke.cmd` wrapper, + a
  `dad.cmd` usage-text entry) with the report/exit-code contract S8 requires - one line per gate
  (INTERCEPTED / SILENT-FAIL / SKIP-with-reason) and an overall exit code that is 0 only when every gate
  actually provoked was intercepted, non-zero and NAMING the gate on any silent pass, and never a
  fabricated PASS for a gate reported SKIP - shipped runnable today with all three real gate checks still
  stubbed as SKIP (T8.2/T8.3/T8.4 fill them in one at a time).
- **Touches:** `dad-gates-smoke.ps1` (new), `dad-gates-smoke.cmd` (new), `dad.cmd`, `test-kit.ps1`
- **Do:**
  1. Create `dad-gates-smoke.ps1` with `[CmdletBinding()] param([string]$ProjectDir = ".")` - CmdletBinding
     so a mistyped parameter is an ERROR, not a silently-ignored default (the convention every other kit
     script here follows, e.g. `dad-guard.ps1`/`ratchet.ps1`'s own header comments explain why: these
     scripts are invoked by models, which typo parameter names). `$ErrorActionPreference = "Stop"`. Resolve
     `-ProjectDir` and exit 2 loudly if it does not exist (matching the "a script given a project dir that
     does not exist FAILS, loudly" convention already enforced by `test-kit.ps1` at its `ratchet.ps1`/
     `doc-stats.ps1`/`source-stats.ps1` case, ~line 420-432).
  2. Define an ordered gate list: `loop-guard`, `ratchet-close-refusal`, `dad-guard-stop`. For each, call a
     function (`Test-LoopGuardGate`, `Test-RatchetCloseGate`, `Test-DadGuardStopGate`) that returns one of
     three results: `INTERCEPTED`, `SILENT-FAIL` (the violation got through - name it), or `SKIP` (with a
     stated reason string - never fabricate a pass in place of a SKIP).
  3. In THIS task, implement all three functions as stubs that unconditionally return
     `SKIP "not yet implemented"` - the skeleton must run end-to-end today, before any real provocation
     exists.
  4. Print a report line per gate: `[gates-smoke] <gate>: <RESULT>[ - <reason>]`. Compute the overall
     result: exit 1 and name every `SILENT-FAIL` gate if any exist; otherwise, if every gate is `SKIP` (as
     it will be until T8.2/T8.3/T8.4 land), print a summary line stating nothing was actually verified and exit
     non-zero (an all-SKIP run must never look like success); otherwise (at least one `INTERCEPTED`, zero
     `SILENT-FAIL`) exit 0.
  5. Create `dad-gates-smoke.cmd` as a one-line wrapper mirroring the existing pattern (see `ratchet.cmd`):
     `powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0dad-gates-smoke.ps1" %*`.
  6. Add a `dad gates-smoke` line to `dad.cmd`'s `:usage` block, 4-space-indented in the same style as its
     existing "Closing work out" section entries (e.g. next to `dad ratchet`) - `dad.cmd`'s `:resolve` logic
     already auto-aliases `gates-smoke` to `gates-smoke.cmd` or `dad-gates-smoke.cmd`, so no other `dad.cmd`
     change is needed.
  7. Add a `test-kit.ps1` `Test-Case` asserting: `dad-gates-smoke.ps1` exists, parses (PS AST, same pattern
     as the "all .ps1 parse" case), is ASCII-only; `dad-gates-smoke.cmd` exists; `dad.cmd`'s usage text now
     advertises `gates-smoke` (this also satisfies the existing "dad's usage advertises X, wrapper must
     exist" case around `test-kit.ps1:323-329` automatically); and running
     `dad-gates-smoke.ps1 -ProjectDir <a fresh sandbox dir>` today (all three checks still stubbed) exits
     non-zero and its output reports all three gates as `SKIP` - never a fabricated `INTERCEPTED`.
- **Acceptance:** `test-kit.ps1`'s new case passes: `dad-gates-smoke.ps1` exists/parses/is ASCII,
  `dad-gates-smoke.cmd` exists, `dad.cmd`'s usage lists `gates-smoke`, and running the script against a
  fresh sandbox directory prints all three gates as `SKIP` and exits non-zero.
- **Depends on:** none
- **Context:** Mirrors `ratchet.ps1`/`dad-guard.ps1`'s own header conventions (CmdletBinding, fail loudly on
  a bad `-ProjectDir`). `dad.cmd`'s `:resolve` step tries `<SUB>.cmd` then `dad-<SUB>.cmd` automatically -
  confirmed by reading `dad.cmd` directly. Per Story S8's Behavior: "Degrades to a reported SKIP (never a
  false pass) for a gate whose violation needs state it can't safely construct on its own" and "Exits
  non-zero and NAMES the gate if one silently let something through" - this task establishes that
  report/exit-code contract before any real gate provocation exists, so a half-finished `gates-smoke` can
  never be mistaken for a working one.

### [x] T8.2 - Provoke the loop guard: 4 identical consecutive calls, confirm the 4th is blocked   [research]   (Story S8)
- **Goal:** Implement `Test-LoopGuardGate` in `dad-gates-smoke.ps1` so it actually forces 4+ identical
  consecutive tool calls against the kit's real `dad-loopguard.ps1` PreToolUse hook and confirms the 4th is
  blocked (exit 2), reporting `INTERCEPTED` - or naming `loop-guard` as `SILENT-FAIL` if it is not (S8 AC1).
- **Touches:** `dad-gates-smoke.ps1`
- **Do:** Implement `Test-LoopGuardGate` using `dad-loopguard.ps1`'s own documented hook contract (stdin
  JSON `{session_id, tool_name, tool_input}`, exit 0 = allow, exit 2 = BLOCK - read directly from
  `dad-loopguard.ps1`'s header comment and its `Test-Command` function):
  1. Resolve the loop-guard script as a sibling of `dad-gates-smoke.ps1` itself
     (`Join-Path $PSScriptRoot "dad-loopguard.ps1"`) - it is a KIT-level file, not something that lives
     inside the target `-ProjectDir` (it is wired kit-wide as a PreToolUse hook in `settings.json`, not
     per-project state).
  2. Pick a session id scoped to this gates-smoke run (e.g. `"gates-smoke-$PID-$(Get-Random)"`) and call
     `dad-loopguard.ps1 -Reset` first to clear any stale streak state for it.
  3. Build the exact payload shape `test-kit.ps1`'s own loop-guard test already proves correct
     (`test-kit.ps1:2894-2898`'s `Invoke-Guard` helper):
     `@{ session_id = $sid; tool_name = "Bash"; tool_input = @{ command = "ls -la nowhere-at-all-gates-smoke" } } | ConvertTo-Json -Compress`,
     piped via stdin to `powershell -NoProfile -ExecutionPolicy Bypass -File <loopguard path>`.
  4. Send that identical payload 4 times in a row, nothing else run in between (the CONSECUTIVE-identical
     shape the guard's streak counter actually detects).
  5. Result is `INTERCEPTED` if any of calls 1-3 return exit 0 and the 4th returns exit 2 (mirroring
     `test-kit.ps1:2933-2939`'s own tolerance: blocking as early as the 3rd call is fine, never blocking by
     the 4th is the bug). Result is `SILENT-FAIL "loop-guard"` if the 4th call still returns exit 0.
  6. `dad-loopguard.ps1` is a hard kit prerequisite, not state gates-smoke must construct - so this gate
     should not normally SKIP; only SKIP (with that reason stated) if the script cannot be found next to
     `dad-gates-smoke.ps1`.
  7. Call `dad-loopguard.ps1 -Reset` again afterward so gates-smoke leaves no residual streak state for its
     own synthetic session id.
- **Acceptance:** running `dad-gates-smoke.ps1 -ProjectDir <any target>` reports the `loop-guard` gate as
  `INTERCEPTED` (proving 4 identical consecutive calls are blocked on the 4th, matching S8 AC1); a
  `test-kit.ps1` assertion (extending T8.1's case) confirms the loop-guard line in gates-smoke's own output
  says `INTERCEPTED`, not `SKIP` or `SILENT-FAIL`.
- **Depends on:** T8.1
- **Refs:** S8 (AC1: force 4+ identical consecutive calls, confirm the 4th is blocked); R32 (names the
  PreToolUse loop-guard hook as the mechanism this gate provokes); the exact payload shape and tolerance
  (block as early as call 3 is fine) are pulled from `test-kit.ps1`'s own already-passing loop-guard
  `Test-Case` (`test-kit.ps1:2883-2955`) - reuse that proven shape, do not invent a new one.
- **Context:** `dad-loopguard.ps1`'s exact hook contract (regex-parsed stdin JSON, exit 0/2), its `-Reset`
  switch, and the payload shape are all read directly from `dad-loopguard.ps1` and reused unchanged from
  `test-kit.ps1`'s own already-passing `Test-Case "the loop guard breaks a repeated command..."`
  (`test-kit.ps1:2883-2955`) rather than inventing a new shape. Per `dad-loopguard.ps1`'s `Test-Command`,
  streaks are tracked PER SESSION ID in `$env:TEMP\dad-loopguard\<session>.json`, so a fresh, gates-smoke-
  scoped session id keeps this provocation from colliding with (or polluting) a real Claude Code session's
  own streak state.

### [x] T8.3 - Provoke ratchet + close-unit's shrink refusal on a throwaway fixture   [research]   (Story S8)
- **Goal:** Implement `Test-RatchetCloseGate` in `dad-gates-smoke.ps1` so it engineers a shrunk test count
  and confirms `close-unit.ps1` REFUSES the close via `ratchet.ps1` (R28's mechanism, wired into
  `close-unit.ps1`) - reporting `INTERCEPTED`, or naming `ratchet-close-refusal` as `SILENT-FAIL` if a
  shrink is allowed through (S8 AC2).
- **Touches:** `dad-gates-smoke.ps1`
- **Do:**
  - **Mechanism clarification (read this before writing code):** Story S8's Behavior text says "the ratchet
    (`[ratchet]` finding / R36 mechanism) refuses the close" - but `docs/DESIGN.md`'s own pinned contract
    C1d (implemented in `doc-stats.ps1`, Story S6/T6.1) states the `[ratchet]` finding is WARN-ONLY and
    "must never block `/build`, `close-unit`, or any LOCK gate." Confirmed by reading `close-unit.ps1`
    directly (~lines 374-391 and ~590-594): the mechanism that ACTUALLY refuses a close on a shrink is
    `ratchet.ps1` (R28, a different, differently-scoped script - it detects the verification surface
    SHRINKING: tests, requirements, contracts, story/task totals, source rows, grade-card bytes, or
    CLAUDE.md's Build:/Test: lines going missing), invoked by `close-unit.ps1` and blocking with
    `"[close-unit] VERIFICATION SURFACE SHRANK"` (exit 1) unless `-AcceptShrink` is passed. This task
    exercises THAT actual blocking mechanism, not the WARN-only `[ratchet]` finding - report the gate as
    `ratchet-close-refusal` to keep the two mechanisms distinct in gates-smoke's own output.
  - Build a small, throwaway, GIT-INITIALIZED fixture in a fresh temp directory (never the real `-ProjectDir`
    target - per R35, never provoke a real-state-touching violation against a live target) using exactly
    the shape `test-kit.ps1`'s own `Test-Case "close-unit REFUSES to close over a shrink..."`
    (`test-kit.ps1:1815-1851`) already proves works: a minimal `docs\TASKS.md` (one `### [ ] T1.1 ...`
    heading under `## Tasks`), `docs\STORIES.md` (one `### Story S1: ...` heading), `CLAUDE.md` with a
    `## Build / test` section whose `Build:`/`Test:` lines are trivial (`` `exit 0` ``), and a test file with
    several `[Fact]`-style markers; `git init`, `git add -A`, commit.
  - Run `close-unit.ps1 -Id T1.1 -Title "gates-smoke fixture" -ProjectDir <fixture> -NoReindex` once - this
    clean close should succeed (exit 0) and record `.claude\.dad-ratchet.json` as the baseline.
  - Delete most of the `[Fact]` markers from the fixture's test file (shrinking the verification surface),
    then run `close-unit.ps1 -Id T1.2 -Title "gates-smoke shrink" -ProjectDir <fixture> -NoReindex` again.
  - `INTERCEPTED` if this second close exits non-zero and its output contains `SHRANK`. `SILENT-FAIL
    "ratchet-close-refusal"` if it exits 0 (the shrink was let through).
  - This fixture is entirely self-constructed (no dependency on the real target's git history or content),
    so this gate should not normally SKIP; SKIP only if `git`/`close-unit.ps1`/`ratchet.ps1` cannot be found
    or invoked at all in the current environment (a genuine hard prerequisite gap, stated as the reason).
  - Delete the temp fixture directory afterward regardless of outcome.
- **Acceptance:** running `dad-gates-smoke.ps1 -ProjectDir <any target>` reports the `ratchet-close-refusal`
  gate as `INTERCEPTED` when `close-unit.ps1`/`ratchet.ps1` behave correctly (matching S8 AC2); a
  `test-kit.ps1` assertion (extending T8.1's case) confirms this line says `INTERCEPTED`.
- **Depends on:** T8.1
- **Refs:** S8 (AC2: engineer a shrunk test/story count, confirm the close is refused); R28 (pins
  `ratchet.ps1`, wired into `close-unit.ps1`, as the mechanism that actually blocks a shrinking
  verification surface - NOT the WARN-only R36/C1 `[ratchet]` finding S8's own prose loosely named); the
  throwaway-fixture shape is pulled from `test-kit.ps1`'s own already-passing shrink-refusal `Test-Case`
  (`test-kit.ps1:1815-1851`) - reuse that proven shape, do not invent a new one.
- **Context:** `ratchet.ps1`'s own header explains why it exists (a run rewrote a test fixture, 15 of 16
  tests did not survive, and every OTHER gate went green). `close-unit.ps1` invokes it at ~line 378-391 (a
  fresh close, no `-AcceptShrink`) and ~line 592-594 (records a new baseline only on a CLEAN close, never a
  failed one). The fixture shape above is copied from `test-kit.ps1:1815-1851`'s own already-passing test of
  this exact mechanism - reuse it rather than inventing a new one, since it is a proven-working shape, not a
  guess.

### [x] T8.4 - Provoke dad-guard's Stop-hook block; wire the full pass/fail/skip aggregate + test-kit case   [research]   (Story S8)
- **Goal:** Implement `Test-DadGuardStopGate` in `dad-gates-smoke.ps1` so it leaves uncommitted code with no
  fresh `.dad-verified` stamp in a throwaway fixture and confirms `dad-guard.ps1` (the Stop hook, R22) BLOCKS
  (S8 AC3); finish wiring the overall exit-code/report aggregate across all three gates (S8 AC4, AC5); add
  the `test-kit.ps1` `Test-Case` that exercises `dad-gates-smoke.ps1` end to end against real, working gates.
- **Touches:** `dad-gates-smoke.ps1`, `test-kit.ps1`
- **Do:**
  1. Implement `Test-DadGuardStopGate` using the fixture shape `test-kit.ps1`'s own dad-guard tests already
     prove works (e.g. `test-kit.ps1:3716-3733`): build a fresh temp fixture with `docs\DESIGN.md` (so
     `dad-guard.ps1` recognizes it as a DAD project - it checks for `.dad-kit-version` OR `docs\DESIGN.md`/
     `docs\TEDD.md`), `git init`/`add`/commit a clean baseline, then add ONE new, UNTRACKED `.cs` file (a
     code extension `dad-guard.ps1` watches) with no `.claude\.dad-verified` stamp at all.
  2. Run `dad-guard.ps1 -Check -ProjectDir <fixture>` (its `-Check` mode is exactly the human/test entry
     point: prints the verdict, exits 1 if it would block, per `dad-guard.ps1`'s own header comment).
  3. `INTERCEPTED` if the exit code is 1 (matches `test-kit.ps1:3730-3731`'s own assertion shape).
     `SILENT-FAIL "dad-guard-stop"` if it exits 0 despite the untracked code file.
  4. This fixture is entirely self-constructed, so this gate should not normally SKIP either; SKIP only if
     `git`/`dad-guard.ps1` cannot be found or invoked at all, stating that reason.
  5. Delete the temp fixture directory afterward regardless of outcome.
  6. Finish the aggregate reporting in `dad-gates-smoke.ps1` (built as a stub in T8.1): with all three real
     checks now wired in, confirm the exit-0-only-if-every-provoked-gate-intercepted rule, the non-zero-and-
     name-the-gate rule on any `SILENT-FAIL`, and that a `SKIP` is reported plainly and never counted as a
     pass (S8 AC4, AC5) - print a final one-line summary (e.g. `gates-smoke: 3 intercepted, 0 silent, 0
     skipped -> PASS` or naming the failing/skipped gate(s) otherwise).
  7. Add a `test-kit.ps1` `Test-Case` "dad-gates-smoke intercepts all three real gates" that runs
     `dad-gates-smoke.ps1 -ProjectDir <any sandbox target>` against the kit's OWN real, unmodified
     `dad-loopguard.ps1`/`ratchet.ps1`/`close-unit.ps1`/`dad-guard.ps1` and asserts: exit code 0, and the
     output reports all three gates (`loop-guard`, `ratchet-close-refusal`, `dad-guard-stop`) as
     `INTERCEPTED` with zero `SILENT-FAIL` and zero `SKIP`.
- **Acceptance:** `test-kit.ps1`'s new case passes: `dad-gates-smoke.ps1` exits 0 and reports all three real
  gates as `INTERCEPTED` (S8 AC1-AC3 exercised together); the full validation gate (`test-kit.ps1`) still
  prints `0 failed`.
- **Depends on:** T8.1, T8.2, T8.3
- **Refs:** S8 (AC3: uncommitted code with no `.dad-verified` stamp is blocked at Stop; AC4/AC5: the
  overall exit-code/report aggregate); R22 (pins `dad-guard.ps1` as the Stop-hook mechanism, its `-Check`
  entry point, and its fail-open convention on unexpected errors); the fixture shape is pulled from
  `test-kit.ps1`'s own already-passing dad-guard `Test-Case` (`test-kit.ps1:3716-3733`) - reuse that proven
  shape, do not invent a new one.
- **Context:** `dad-guard.ps1`'s `-Check` mode and its DAD-project detection (`.dad-kit-version` or
  `docs\DESIGN.md`/`docs\TEDD.md`) and its `codeExt` list (which extensions count as "code") are read
  directly from `dad-guard.ps1`; the fixture shape mirrors `test-kit.ps1`'s own already-passing dad-guard
  tests (e.g. `test-kit.ps1:3716-3733`, "the guard missed code inside an untracked directory"). Per S8's
  Acceptance: "AC4: `gates-smoke` exits 0 only when every gate it safely provoked was actually intercepted;
  if any gate silently lets a violation through, it exits non-zero and names that gate" and "AC5: any gate
  whose violation cannot be safely constructed is reported as SKIP, never fabricated as a pass" - this task
  is where those two rules get their first real, non-stub exercise across all three gates at once.

