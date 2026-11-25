# Archived tasks - story S13
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T13.1 - gates-smoke's FOURTH assertion: the block line actually LANDED in the fixture's log   (Story S13)
- **Goal:** After provoking each gate in its own throwaway fixture, `dad-gates-smoke.ps1` reads that
  fixture's `grades/gates-log.jsonl` and REQUIRES a matching `"decision":"block"` line for that gate -
  reporting `SILENT-FAIL "<gate>-log"` and exiting non-zero otherwise (S13 AC1, AC2, AC3).
- **Touches:** `dad-gates-smoke.ps1`
- **Do:**
  1. For each of the three gates `gates-smoke` already provokes (`loop-guard`, `ratchet-close-refusal`,
     `dad-guard-stop` - T8.2/T8.3/T8.4), after the existing INTERCEPTED determination, read the fixture's
     `grades\gates-log.jsonl` and look for a line whose `gate` matches THAT gate's id AND whose `decision`
     is `block`. Parse with `ConvertFrom-Json` per line; do not substring-match the whole file.
  2. The match must be on BOTH the gate name AND `"decision":"block"` (S13 AC3): an `allow` heartbeat line,
     or a `block` line belonging to a DIFFERENT gate, does NOT satisfy the assertion.
  3. A gate that INTERCEPTED but did NOT log reports `SILENT-FAIL "<gate>-log"` (naming the gate, with the
     `-log` suffix so it is distinguishable from the gate itself failing) and makes the run exit non-zero -
     exactly the same shape as the three existing gate assertions.
  4. A gate already reported as `SKIP` stays a `SKIP` and is never upgraded to a pass by this new check.
  5. Change NO gate script's verdict or exit code, and make no runtime writer block, warn or self-check.
     C3f's split is the point: runtime stays silent and fail-open; the PROOF lives here, at smoke time.
  6. Note that the fixture path is `grades\gates-log.jsonl` INSIDE each throwaway fixture - each gate's
     fixture owns its own log, and gates-smoke must never read the real project's log.
- **Acceptance:** running `dad-gates-smoke.ps1` against working, wired gates reports each gate as
  intercepted-and-logged and exits 0 (S13 AC1). With a writer deliberately disabled so a gate fires but its
  line never lands, the run prints `SILENT-FAIL "<gate>-log"` naming that gate and exits non-zero (S13
  AC2), reproducing C3f's worked trace:
  `dad-guard-stop INTERCEPTED (NOT LOGGED) -> SILENT-FAIL "dad-guard-stop-log"`, `exit 1`.
- **Depends on:** T9.1, T9.2, T9.3
- **Refs:** Story S13 (AC1, AC2, AC3 - the fourth assertion, the `SILENT-FAIL "<gate>-log"` shape, and the
  gate-name-AND-decision match rule); `docs/DESIGN.md` C3f (which pins this assertion and its reasoning:
  "without this, the one thing that can still fail silently is the WRITER WIRING itself"), and its
  invariant that logging NEVER changes a gate's own verdict; C3b (the `decision` field being matched on);
  C3a (the `grades/gates-log.jsonl` path).
- **Context:** READ `docs/DESIGN.md` C3f and Story S13 directly. S13 exists as its OWN unit precisely
  because C3f is new scope against a story that is already DONE/closed: S8 is a PREDECESSOR, not a
  dependency to reopen - this task extends the `dad-gates-smoke.ps1` command T8.1-T8.4 shipped, and T8.x's
  cards stay closed and their acceptance criteria are not edited after the fact. Under R38, a gate that
  cannot be SHOWN to have fired is not a gate, so the proof has to be an ACTIVE assertion, not the absence
  of an error.

### [x] T13.2 - dad-doctor reports the gate log's size, line count and newest-entry age (C3d/C3f)   (Story S13)
- **Goal:** `dad-doctor` reports a project's `grades/gates-log.jsonl` size, line count and newest-entry
  AGE, WARNing past 5 MB and naming the manual roll as the fix - and handles a project with no log at all
  without erroring (S13 AC4).
- **Touches:** `dad-doctor.ps1`
- **Do:**
  1. Add a report line for the project's `grades\gates-log.jsonl` giving its SIZE, its LINE COUNT, and the
     AGE OF ITS NEWEST ENTRY (derived from the last line's `ts`, which C3b pins as
     `yyyy-MM-ddTHH:mm:ss.fffZ`).
  2. WARN past 5 MB, and in that WARN NAME THE MANUAL ROLL as the fix: a human renames the file to
     `grades/gates-log-<yyyy-MM-dd>.jsonl`, after which the next append creates a fresh log with a genesis
     record (T9.6). Do NOT implement any automatic roll, trim or truncation - C3d forbids it outright,
     because for a COMMITTED file a size-triggered roll bounds the working tree but not the repository.
  3. A project with NO log at all reports that plainly and does not error (S13 AC4's second half), matching
     `dad-doctor`'s existing reporting style for absent optional artifacts.
  4. This is a REPORT only - `dad-doctor` must not modify, create or rename the log.
- **Acceptance:** `dad-doctor` run against a project whose `grades\gates-log.jsonl` exists prints its size,
  line count and newest-entry age on one report line; run against a project with NO log it says so and
  exits without error; and given a log over 5 MB it emits a WARN whose text names the manual roll
  (`grades/gates-log-<yyyy-MM-dd>.jsonl`) as the fix.
- **Depends on:** T9.1
- **Refs:** Story S13 (AC4); `docs/DESIGN.md` C3d ("`dad-doctor` REPORTS the log's size, line count and
  newest-entry age, and WARNs past 5 MB, naming the manual roll as the fix" - plus the reasoning for why no
  automatic roll may ever be added); C3f ("`dad-doctor` additionally reports the newest-line age of a
  project's log, alongside C3d's size/count"); C3b (the `ts` format the age is computed from).
- **Context:** READ `docs/DESIGN.md` C3d directly. The 5 MB threshold and the manual-roll convention are
  pinned there; do not invent a different threshold or a different filename convention. Declare the
  threshold as a named constant rather than an inline magic number, matching the convention other thresholds
  in this kit already follow.

### [x] T13.3 - test-kit.ps1 Test-Cases for the fired-but-unlogged gate and the dad-doctor log report   (Story S13)
- **Goal:** The full validation gate mechanically proves T13.1's fourth assertion actually catches a
  fired-but-unlogged gate and actually rejects a near-miss line, and that T13.2's `dad-doctor` report
  behaves on both a present and an absent log (S13 AC5).
- **Touches:** `test-kit.ps1`
- **Do:**
  1. **AC2 case - a fired-but-unlogged gate must be MANUFACTURABLE in the test, not simulated by editing
     the assertion** (S13 AC5 says this in as many words). Build a sandbox in which a gate genuinely fires
     but its line never lands - for example by pointing the gate at a fixture whose log path is not
     writable, or by running the gate with its writer's project resolution deliberately unavailable - then
     assert `dad-gates-smoke.ps1` prints `SILENT-FAIL "<gate>-log"` NAMING that gate and exits non-zero.
  2. **AC3 case - the near-misses.** Seed a fixture's `grades\gates-log.jsonl` with (a) an `allow` line for
     the right gate and (b) a `block` line for a DIFFERENT gate, and assert NEITHER satisfies the assertion:
     the run still reports `SILENT-FAIL "<gate>-log"`. Then add the matching gate+`block` line and assert
     the run passes. This is the case that proves the match is on gate name AND decision, not on either
     alone.
  3. **AC4 case.** Run `dad-doctor` against a fixture WITH a `grades\gates-log.jsonl` and assert the size,
     line count and newest-entry age are all reported; run it against a fixture with NO log and assert it
     reports that plainly and exits without error.
  4. Use sandbox fixtures throughout, never a real project, per the R35 sandboxing convention this file's
     other fixture tests already follow.
- **Acceptance:** `test-kit.ps1` contains these `Test-Case`s; running the full validation gate
  (`test-kit.ps1`) prints `0 failed`, with the fired-but-unlogged case, both near-miss cases, and both
  `dad-doctor` cases passing.
- **Depends on:** T13.1, T13.2
- **Refs:** Story S13 (AC5, and AC2/AC3/AC4 which these cases cover); `docs/DESIGN.md` C3f (the assertion
  under test and its worked trace); C3b (the `decision` values the near-miss cases exercise).
- **Context:** READ Story S13's AC5 directly - it forbids simulating the failure by editing the assertion,
  which is the shortcut that would make this whole case worthless. The existing gates-smoke `Test-Case`
  from T8.1/T8.4 and T9.4's gate-log coverage are the structural patterns to mirror (sandbox fixture -> run
  the script -> assert on output and exit code).

