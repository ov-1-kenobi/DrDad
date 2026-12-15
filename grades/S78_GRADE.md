# Story S78 - Hybrid on Basalt (servers manifest, readiness check, install -Hybrid -Server Basalt, local_generate on Basalt) : report card

**Current grade: B**  (as of 2026-12-15, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-15        | B     | initial implementation; capped at B: 2 closes of T78.6 blocked for failing fast tests (grades/S78_EVIDENCE.md:11-12) |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-15): tests exit 0, 54 ran; closes blocked for failing tests: 2; build-failure blocks: 0; open findings naming S78: 0; grade cap: B

- Correctness: matches C12 as read in the code. Readiness checks run in C12's order, first failure wins (install-mode.ps1:129-162). The version compare is numeric, via `[version]` (install-mode.ps1:146, :158). The refusal line is at install-mode.ps1:164-166. The config bytes are built in C12's key order (install-mode.ps1:173-184). Server resolution is pure and runs before any write (install.ps1:56-65). The config is written first (install.ps1:266-270) and the env values last (install.ps1:329-346). local_generate branches on `DraftUrl` and sends `reasoning_effort = "none"` (local-tools/Rag.cs:162-166, :825-848).
- Acceptance: AC1-AC9 each have named cases at test-kit.ps1:12221-12590, :13877-13904, :14044-14154. AC10/AC11 [human] are recorded in docs/measurements/basalt-hybrid-20261214.md:12-68 (275.6 t/s; (a) yes per request, (b) accepted so no fallback needed, (c) verbatim /health JSON with 4 extra fields).
- Gaps:
  - AC1 is tested against a proxy oracle. test-kit.ps1:12501-12518 compares the no-server `-Hybrid` settings.json with "Cloud install + LOCALTOOLS_HYBRID". The AC asks for the pre-change install. A regression that changed Cloud and Hybrid the same way would pass.
  - AC6 was NOT re-run at the story close. The three T78.6 cases sit inside `if (-not $SkipBuild) {` (test-kit.ps1:13771), and the Story test passes `-SkipBuild`. So the "54 ran" does not include them. They passed only at T78.6's own close, after two refused attempts.
- Design: no scope creep found. `-Local -Server Basalt` is refused as the interim default (install-mode.ps1:226-229), which S79 T79.1 replaces. `-WithOllamaModels` (install.ps1:149-153, install-mode.ps1:212) comes from change `basalt-ollama-models-switch` (comment at install.ps1:150), not from the original S78 text. It is covered by test-kit.ps1:12590.
- Draft prefix: the real prefix is `[LOCAL DRAFT from <model> - verify before use]` (local-tools/Rag.cs:848). The story text says `[LOCAL DRAFT - verify before use]` (docs/STORIES.md:2216). T78.6 step 3 kept the prefix unchanged per the Open-questions default, and test-kit.ps1:13886 tolerates both forms. Consistent with the default, but the story wording is out of date.
- Quality:
  - Readable and consistently commented with C12 citations. Teardown removes env values in both the .bak and no-.bak branches (uninstall.ps1:110-118) and deletes only the one fallback file under the owner's folder (uninstall.ps1:154-157).
  - `dad-doctor.ps1` adds an env test seam `DAD_BASALT_BASEURL` (dad-doctor.ps1:268-279). It also moves the I2 expected URL, so with the seam set the I2 check compares against the stub. This is acceptable for a test, but undocumented outside the comment.
  - `Get-BasaltConfigPath` reads `$env:USERPROFILE` (install-mode.ps1:186). uninstall reads `$claude\drdad` (uninstall.ps1:155). They agree only while `-ClaudeDir` = `%USERPROFILE%\.claude`.
- Hygiene: the commits touch only the files declared in the story's Data line (grades/S78_EVIDENCE.md:14-88). There are no new `.ps1` files, so no `.cmd` wrapper or uninstall-list change is needed.
- Documents: I did not read README/GUIDE/CHEATSHEET/CHANGELOG this pass (the search budget ran out). AC9 rests on the case at test-kit.ps1:14154 and on T78.11's close.
- Verification mode (machine-state ACs):
  - AC3/AC4/AC5: code-review verified 2026-12-15, plus sandbox cases via `DAD_INSTALL_SANDBOX` and a sandbox USERPROFILE (test-kit.ps1:12395-12590). The grader did not run them.
  - AC8: code-review verified 2026-12-15, plus sandbox cases via `uninstall.ps1 -ClaudeDir <sandbox>` (test-kit.ps1:14113-14152). The owner's real folder is never targeted.
  - AC10/AC11: live on the owner's machine (docs/measurements/basalt-hybrid-20261214.md:3, :41-68), owner-run, not sandboxed - by design ([human] ACs).

## Suggestions (prioritized; tag each so the team knows who acts)
1. [human] AC6 cases (test-kit.ps1:13877-13904) did not run in the story-close Story test because of `-SkipBuild` (test-kit.ps1:13771). Run `close-unit -Full` or the full suite before the 0.66.0 release or the epic end, and confirm `T78.6` shows 3 passed. Decide whether a C#-touching story's `Story test:` should drop `-SkipBuild`; CLAUDE.md's Build bullet already warns that the skip drops the MCP cases.
2. [human] The T78.10 Open question on the /health shape (docs/measurements/basalt-hybrid-20261214.md:66-68): update C12's UNMEASURED list (AC11 says through `/design` or `/change`). Optionally have the T78.7 stub answer the real 10-field JSON.
3. [dev] Strengthen the AC1 oracle (test-kit.ps1:12501-12518). Compare against a stored pre-S78 baseline settings.json, or a build from `models.json` with `servers` removed (the first option in T78.5 step 6c), not only against the Cloud install.
4. [dev] Make `Get-BasaltConfigPath` (install-mode.ps1:186) and uninstall's `$claude\drdad\basalt_config.json` (uninstall.ps1:155) derive from the same root, so a non-default `-ClaudeDir` cannot leave the generated config behind.
5. [mechanical] Align docs/STORIES.md:2216 / :2228 wording with the shipped prefix `[LOCAL DRAFT from <model> - verify before use]` (local-tools/Rag.cs:848), through the owner, since the story text cites R34 (c).
