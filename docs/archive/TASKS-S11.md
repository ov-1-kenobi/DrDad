# Archived tasks - story S11
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T11.1 - Check S11's draft recommendation against R32 and the Kapitan/Auditor source; cite every claim   [research]   (Story S11)
- **Goal:** S11's written recommendation (Options A/B/C in its Dev notes) cites R32 and
  claude-code-audit-gate's Kapitan/Auditor architecture, and every factual claim in it traces to one of those
  sources or is marked unverified (S11 AC1).
- **Touches:** `docs/STORIES.md` (Story S11's "Recommendation (draft - pending human decision ...)"
  subsection and its AC1 checkbox only)
- **Do:**
  1. Read Story S11 in `docs/STORIES.md` and R32 in `docs/DESIGN.md` directly. The draft recommendation
     ALREADY EXISTS under S11's Dev notes - this task checks and tightens it; it does not rewrite it from
     scratch or change which options it lists.
  2. For each claim the draft attributes to R32, confirm R32's own text says it: "three consecutive runs
     died inside a subagent"; "eleven graded runs in the main loop produced zero loops"; R32(a) the
     `PreToolUse` hook does not fire for a subagent's tool calls; R32(b) `tools:` frontmatter does not
     restrain it; R32(c) the transcript cannot reliably be exported; "nothing can interrupt a spawn", so the
     remaining win is DETECTION (`dad watch`, R33). Correct any claim that overstates R32; name the R-id
     next to each one.
  3. Confirm the Option B text names claude-code-audit-gate (fotografvecerek-ai), its two separate Claude
     Code processes ("Kapitan" building / "Auditor" reviewing), and the HANDOFF -> EVIDENCE -> VERDICT bus,
     as S11's Context states them.
  4. Where the draft asserts something neither R32 nor S11's Context supports (for example, whether a
     second Claude Code process's OWN hooks would govern its tool calls, which R32(a) leaves open for a
     separate process), mark it `(unverified - would need measurement)` rather than stating it as fact.
     R37(c) is the precedent: vendor behavior is a hypothesis until measured.
  5. Confirm the draft weighs the structural gain (closes R32's gap by construction) against the cost of
     coordinating two live sessions, as S11's Behavior requires. Tick S11 AC1.
  6. Write NO code, script, hook, agent or command. Edit nothing outside S11's Recommendation subsection
     and its AC1 checkbox.
- **Acceptance:** S11's Recommendation subsection names R32 and claude-code-audit-gate's Kapitan/Auditor
  (HANDOFF -> EVIDENCE -> VERDICT) architecture; every claim attributed to R32 matches R32's text in
  `docs/DESIGN.md` or is marked unverified; the gain-vs-two-session-cost tradeoff is stated; S11 AC1 is
  ticked; and the full validation gate (`test-kit.ps1`, which includes the ASCII-only check) prints
  `0 failed`.
- **Depends on:** none
- **Refs:** Story S11 (Goal, Context, Behavior, AC1, and the existing draft Recommendation); `docs/DESIGN.md`
  R32 (the baseline being evaluated), R33 (`dad watch` as detection), R37(c) (measured-not-assumed
  precedent).
- **Context:** This is a SPIKE: the deliverable is text, not a feature. S11 says "Do NOT implement anything
  for this story" twice. The draft already contains Option A (status quo, same-session Task-tool subagent),
  Option B (fully separate OS process, Kapitan/Auditor pattern) and Option C (hybrid - separate-process only
  for the single highest-stakes verification point). Do not add an Option D and do not pick one.

### [x] T11.2 - Confirm S11 defers the A/B/C choice to a human and commits to building nothing   [research]   (Story S11)
- **UPDATE 2026-09-30:** the human DECIDED (Option A + computed checks - see S11's "Decision" paragraph and
  Story S18), so this task closes on: the pending-decision statement is preserved as history, the Decision
  paragraph records A and that B/C are NOT built, and no task or story builds toward B or C (grep verified).
  The "no option labelled chosen" wording below applies to the write-up BEFORE the Decision paragraph.
- **Goal:** S11's recommendation explicitly states it is a **[human]** decision pending approval and does not
  commit to building any option (S11 AC2), so the spike can close with the decision still open.
- **Touches:** `docs/STORIES.md` (Story S11's Recommendation subsection and its AC2 checkbox only)
- **Do:**
  1. Confirm the Recommendation contains an explicit line marking the choice as **[human]** and pending,
     listing (A) same-session for all agents, (B) separate-process for all high-stakes agents, (C) hybrid,
     and saying no build work follows from S11 until a human answers. The draft already has such a line -
     keep it; fix it only if T11.1's edits weakened it.
  2. Check the wording picks NO option: a "recommended" or "leaning" label on A, B or C is a commitment and
     must be reworded as a tradeoff statement. The draft's "argues ... toward a hybrid" framing is allowed
     ONLY if the same paragraph still defers the pick to the human.
  3. Grep `docs/TASKS.md` and `docs/STORIES.md` for any task or story that builds toward a separate-process
     auditor, a HANDOFF/EVIDENCE/VERDICT bus, or a second Claude Code session. There must be none; if one
     exists, report it rather than deleting it.
  4. Tick S11 AC2. Do not change S11's `<!-- Status: ... -->` marker by hand - closing the story is
     close-unit's job.
  5. Write NO code, script, hook, agent or command.
- **Acceptance:** S11's Recommendation contains an explicit **[human]** pending-decision statement naming
  options A, B and C and stating that no build work follows until a human picks; no option is labelled as
  chosen or recommended; a grep of `docs/TASKS.md` and `docs/STORIES.md` finds no task building toward any
  option; S11 AC2 is ticked; and the full validation gate prints `0 failed`.
- **Depends on:** T11.1
- **Refs:** Story S11 (Context: "Explicitly mark this as a [human]-flagged decision - do not build toward
  either answer until a human picks one"; Behavior; AC2; Dev notes: "nobody has picked option A, B or C
  yet").
- **Context:** S11 compares this to architect-agent forcing a human-approved pin on an underspecified
  contract rather than guessing: the spike's job is to make the decision EASY for a human, not to make it.
  Closing S11 closes the write-up only; the A/B/C decision itself stays open, and any later work toward it
  needs its own story after the human decides.

