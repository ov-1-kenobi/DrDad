# Story S53 - Walking skeleton: one MODIFIED requirement through dad change-impact and dad change-apply into a LOCKED design : report card

**Current grade: A**  (as of 2026-11-28, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-11-28        | A     | initial implementation (T53.1 43a9c9e, T53.2 a2446e2, T53.3 1c10c57); no cap (grade cap: none) |

## Assessment (this iteration)
Evidence (close-unit, 2026-11-28): tests exit 0, 425 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S53: 0; grade cap: none

I did not run the suite (no shell); the evidence line above is close-unit's full-suite run, so the
build-gated e2e cases (which SKIP under -SkipBuild) did run there.

- Correctness: the flow works end to end as the story's Behavior describes. Name check first in both scripts
  (change-impact.ps1:19-22, change-apply.ps1:194-197, `-cmatch` in change-lib.ps1:9-11 so `Export-Json` is
  refused). Base hash follows C7 exactly (change-lib.ps1:15-24: TrimEnd, LF join, UTF-8 no BOM, SHA-256, 12 hex).
  Item boundary matches C7 "Item boundaries" (docs/DESIGN.md:2017-2019) at change-lib.ps1:27-43. The seven post-yes
  steps are ONE function, Invoke-ChangeApplySteps/Core (change-apply.ps1:41-188), in C7 order: write (85-112),
  LockCheck via the real source-stats.ps1 (115-122), re-lock with the original Status line byte for byte (125-132),
  proposal Status APPLIED (135-148), move (151-158), reindex AFTER the move (161-171), one commit as
  DrDad <drdad@local> with subject `change <name>: <id> <op>` in heading order (174-185), then
  `Next: /change follow-up <name>` (186). The dot-source guard `if ($MyInvocation.InvocationName -eq '.') { return }`
  (change-apply.ps1:190) keeps the body from running under the seam.
- Acceptance: all 8 ACs covered by cases in test-kit.ps1:15150-15538.
  AC1 -> "S53 AC1: dad change-impact writes Base: and the five Impact lines..." (test-kit.ps1:15181-15208, checks
  `Base: 157297728351`, the five lines, byte-identical docs, idempotent second run, both C7 vectors).
  AC2 -> test-kit.ps1:15305-15327 (exit 3 from cmd.exe and PowerShell, snapshot unchanged, AST check that param()
  is exactly Name,ProjectDir, no `$env:` read) and the dot-source case 15401-15405.
  AC3+AC4 -> "S53 AC3 + AC4 [e2e]..." 15421-15466 (6-space stamp, ONE stamp, R3 untouched, Status LOCKED,
  LockCheck + reindex in output, last line, archive + APPLIED, +1 commit, subject, author, files in commit, clean tree).
  AC5 -> 15228-15248 and 15329-15349. AC6 -> 15265-15288, 15384-15399. AC7 -> 15250-15263, 15351-15382, and
  the DRAFT / no-Status case 15499-15538. AC8 -> 15210-15226. Gap (minor): the AC3 rule "with a second line in the
  proposal's text, that line's indent" (change-apply.ps1:96-97) has no case - the fixture text is one line.
- Design: matches R49-R51 and C7 for S53's slice; the scope fence (change-lib.ps1:134-136) refuses ADDED,
  REMOVED and contract ids whole. Impact block always five lines in C7 order, `none` for empty, whole-word
  citation (change-lib.ps1:166-224). No scope creep; the roll-back is honestly deferred to T54.5 and says so in
  every failure message (change-apply.ps1:83).
- Quality: readable and commented; PS 5.1-safe idioms (no `2>&1` on the exe, change-apply.ps1:160). Two weak
  spots: (a) the pre-answer refusals are copy-pasted into Core (name check 50-53 vs 194-197, fault print 55-59 vs
  214-218, Base loop 60-65 vs 220-225) - a drift risk once S54 adds refusals; (b) Get-ChangeDesignLock
  (change-apply.ps1:24-34) takes `Reads` from the FIRST `Status:` line but `Index` from the first line matching
  `Status: LOCKED` anywhere, indented included - a DRAFT design that holds an indented `Status: LOCKED` example line
  later on would pass the lock refusal, and step (5)/(7) would flip and restore that example line instead of the
  header. The kit's own DESIGN.md has indented `Status: PROPOSED` examples (docs/DESIGN.md:1956, 2122) but no indented
  LOCKED one today, so this is latent.
- Hygiene: both `.cmd` wrappers follow the house one-liner (change-impact.cmd:3, change-apply.cmd:3); VERSION /
  README / CHANGELOG `## 0.63.0 - in progress` (CHANGELOG.md:5) with the S53 paragraph (CHANGELOG.md:132-153).
  The index lands in docs\.index (local-tools\Rag.cs:62), which new-project.ps1:123 and upgrade-project.ps1:277
  gitignore, so the "clean tree" claim holds for kit projects and not just for the fixture.
- Verification mode: AC3/AC4/AC7 touch git state and files - all live-sandboxed: every case builds its own git
  fixture under New-Sandbox (New-ChangeFixture, test-kit.ps1:15154-15172) and the seam helper comment forbids
  pointing it at the kit repo (15408-15409). The interactive yes path through Read-Host (change-apply.ps1:253-255)
  is code-review-only by design (C7 "Test seam"; R51 - no flag may reach it).

## Suggestions (prioritized; tag each so the team knows who acts)
1. [dev] change-apply.ps1:24-34 - make Get-ChangeDesignLock decide on ONE line: take the first `^Status:` line
   (unindented, as docs/DESIGN.md:3) and set Index to it only if it reads LOCKED; add a Test-Case with a DRAFT header
   plus an indented `  Status: LOCKED` example line further down that must refuse with "not LOCKED".
2. [dev] change-apply.ps1:50-65 vs 194-225 - pull the shared pre-answer refusals (name, plan faults, missing Base:,
   lock) into one function both the body and Core call, before S54 adds the rest of R51's list. While there, move
   the PROPOSED-status, duplicate-id and archive-exists checks (73-82), which today run only AFTER the answer, ahead
   of the console check as C7 "Order" step 2 requires - S54 owns those refusals, so this can ride with T54.x.
3. [dev] add a case for the second-line indent rule of AC3 (proposal text with a continuation line indented e.g.
   4 spaces -> stamp at 4 spaces, change-apply.ps1:96-97); today only the one-line 6-space branch is exercised.
4. [mechanical] change-lib.ps1:34 uses `-match` (case-insensitive) for the item start while :29 uses `-cnotmatch`;
   use `-cmatch` on 34 and 39 for consistency with the kebab and id checks.
