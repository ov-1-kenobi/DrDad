# Story S81 - Web grounding reaches the source directly (ingest_url link-first, web_search via C13 provider, one capture folder) : report card

**Current grade: B+**  (as of 2026-12-16, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-16        | B+    | initial implementation; code matches C13 closely, held below A because the story close ran no server cases (no `-Full` on a C# story) |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-16): tests exit 0, 33 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S81: 0; grade cap: none

- No grade cap applies. What each task commit touched comes from the `## Task commits` section of grades/S81_EVIDENCE.md (lines 10-75).
- **Correctness:** matches the intent in docs/STORIES.md:2289-2309 and contract C13 (docs/DESIGN.md:3641-3740).
  - `IngestUrlAsync` (local-tools/Rag.cs:703-737) writes to `WebDir = <DocsRoots[0]>\sources` (Rag.cs:63).
  - A `.md` capture starts with `# Source:` and `Fetched: <UTC yyyy-MM-dd>` (Rag.cs:720, 734).
  - A PDF is written raw, plus the 3-line `.pdf.source.md` sidecar (Rag.cs:725-728).
  - The answer line is `Ingested <url> -> sources/<file>.` (Rag.cs:736), as the C13 (b) worked example says.
  - `WebSearchAsync` (Rag.cs:755-793) reads `EXA_API_KEY` at call time. When it is unset or empty, it answers the pinned none line and makes no request (Rag.cs:742-743, 757-758).
  - The Exa path clamps k to 1..10. It POSTs `{"query","numResults","contents":{"highlights":true}}` to `LOCALTOOLS_SEARCH_URL`, default `https://api.exa.ai/search` (Rag.cs:760-775).
  - Retry rules: one retry, only for 429/500/503/504. On 429 it waits Retry-After, capped at 10 s; otherwise 2 s (Rag.cs:785-790).
  - The error lines match C13 word for word (Rag.cs:747-753).
  - The unreachable catch drops `e.Message` (Rag.cs:781), so request detail cannot leak.
  - Rendering follows the C13 block format (Rag.cs:795-825).
  - The `web_search` description matches the C13 [P] text (local-tools/Tools.cs:38-40).
  - The new `--web-search` CLI door (local-tools/Program.cs:49-59) is the test seam.
- **Acceptance:** each AC has at least one test.
  - AC1: "T81.2 S81 AC1 (direct link)" (test-kit.ps1:14675-14703), "T81.2 S81 AC1 (repeat)" (14705-14738) and "T81.10 S81 [e2e]" (14987-~15060). The cases check the stub saw exactly one GET and no `search|duckduckgo|?q=` request (14684-14685).
  - AC2: the T81.3 cases at test-kit.ps1:14819-14904: none, exa request + render, zero results, errors, retry, unreachable, and "DuckDuckGo gone" (14899).
  - AC3: the T81.4 cases at test-kit.ps1:14906-14970: no credential, no value in errors with a sentinel, offline `.invalid` host, and scan-secrets.
  - AC4: the T81.5 cases at test-kit.ps1:7926-7990: aggregated WARN, stray per-file WARN, one folder (static), and gitignore through `git check-ignore` on a new-project fixture.
  - AC5: "T81.7 S81 AC5 (tool list)" (test-kit.ps1:14972).
  - AC6: "T81.8 S81 AC6 (docs)" (test-kit.ps1:29610-29620). It also covers templates/generic/CLAUDE.md and rejects `EXA_API_KEY=<value>`.
  - C13 (d), no cache: "T81.6 S81 (no cache)" (test-kit.ps1:14742).
  - The CHANGELOG paragraph is in place (CHANGELOG.md:27).
- **Design:** C13 (a)-(d) followed. No contract divergence found. No scope creep in source.
  - The `ingest_url` description was reworded to link-first (Tools.cs:29-33). T81.3 asked for this; C13 does not pin it.
- **Quality:** small, readable, and in the idioms of the file.
  - Nit 1: the field is still named `WebDir` but points at `sources` (Rag.cs:63). test-kit.ps1:7955 needs a comment to explain it.
  - Nit 2: a 200 response whose body is not JSON maps to `SearchErrorLine(500).Replace("HTTP 500", ...)` (Rag.cs:824). That yields "the search provider failed (HTTP 200)", which C13 does not pin and is built by string surgery.
  - Nit 3: the T81.5 "one folder" static case (test-kit.ps1:7944-7960) only catches a literal `"web"` or `docs\web`. The `-not (Test-Path ...\web)` asserts at test-kit.ps1:14686 and 15043 back it up.
- **Hygiene:** build/manifests fine.
  - Commit 866a377 (T81.3) also carried an unrelated new file, `docs/changes/spend-log-journal/proposal.md` (+89 lines; grades/S81_EVIDENCE.md:26). That is a task commit sweeping in another change's work.
- **Gap at the close:** 16 of the 21 S81 cases sit inside `if (-not $SkipBuild) {` (test-kit.ps1:14364). That covers T81.2, .3, .4, .6, .7 and .10. The Story test is `-SkipBuild`, and the close ran 33 cases. So the C# behaviour cases did NOT run at the story close.
  - CLAUDE.md (Validation gate, retro 2026-12-15) requires `close-unit -Full` for a story whose tasks edit `local-tools\*.cs`. S81 edited Rag.cs, Program.cs and Tools.cs (commit 866a377).
  - T81.10's Do step 4 (docs/TASKS.md:2043) explicitly put this off to the end-of-epic full run.
  - I did not see those server cases run. Only the per-task dev reports claim they passed.
- **Verification mode** (machine state: the env var `EXA_API_KEY`, network, files outside the project):
  - AC1/AC2/AC3/AC5: Code-review verified 2026-12-16, plus test design read. The cases set `EXA_API_KEY` / `LOCALTOOLS_SEARCH_URL` / `OLLAMA_HOST` only on the CHILD process (`$psi.EnvironmentVariables`, e.g. test-kit.ps1:15006-15009). Stubs are loopback HttpListeners and outputs go to `New-Sandbox` temp dirs, so the design is sandboxed. I did not run them myself (no shell).
  - Live: T81.9 (docs/TASKS.md:2034) records the owner's real run on 2026-12-16. `ingest_url` wrote `docs/sources/https---www-tonyrobbins-com-e25fe15c.md` with both header lines, and the none line came back without a value. A real Exa search was NOT run (no key).

## Suggestions (prioritized; tag each so the team knows who acts)
1. [human] Decide whether S81 stands closed without its server cases running at the close, which the CLAUDE.md C# rule says should not happen. If not, run `.\test-kit.ps1 -Only "T81\.|MCP server advertises|CLI --reindex|CLI --ingest"` (no `-SkipBuild`) or `close-unit -Full` now and record the count. Also, T81.10's step 4 (docs/TASKS.md:2043) contradicts the retro rule; the taskmap template should not generate that wording again.
2. [dev] Rag.cs:824: give a malformed 200 body its own line, or explicitly reuse the 500 line with HTTP 500. Drop the `.Replace` string surgery. Add a T81.3-style case for a non-JSON 200 body, shown failing against a seed.
3. [mechanical] Rename `WebDir` to `SourcesDir` (Rag.cs:63, 705, 725, 727, 734; the comment at Program.cs:20). Then drop the explanatory comment at test-kit.ps1:7955.
4. [human] Commit 866a377 shipped `docs/changes/spend-log-journal/proposal.md` under T81.3. Confirm that is wanted, and note it for the task-commit scoping retro.
5. [human] The Exa path has never met the real API (T81.9: "NOT run: a real Exa search"). Decide whether one keyed run is wanted before 0.66.0 release notes call Exa supported.
