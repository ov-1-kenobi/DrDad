# Archived tasks - story S81
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T81.1 - [human] `/design` pins R61's four open decisions as ONE contract in DESIGN `## Contracts`: (a) provider or none, (b) capture folder `docs/web` or `docs/sources`, (c) committed or ignored, (d) direct-link cache shape or none - with worked examples   (Story S81)
- **Goal:** the gate S81 states first: no S81 code is written on a guess (S81 Behavior "Gate first"; R61 OPEN (a)-(d); the "two devs would implement this differently" contract gate).
- **Touches:** `docs/DESIGN.md` `## Contracts` (a new contract, the next free id - C12 if none has landed since C11) - written ONLY through the owner-approved path below. No code, no `test-kit.ps1`.
- **Do (the orchestrator and the owner; architect-agent drafts, the owner chooses):**
  1. Read DESIGN `## Contracts`. If a contract citing R61 already pins (a)-(d), record its id in this task's report and stop - the task is done.
  2. Otherwise run `/design` (architect-agent, human-approved options) on R61 only. DESIGN is `Status: LOCKED`, so the contract lands as a `/change` proposal under `docs/changes/<name>/` (`dad change-impact` exits 0) and the OWNER applies it with `dad change-apply` at a console - or the owner unlocks in `/design`; the owner picks which. The agent never edits LOCKED DESIGN prose.
  3. The contract must pin, each with a worked example, everything T81.2-T81.10 need: (a) the provider or "none", how it is selected, its request and response shape with a cited source (a `docs/SOURCES.md` id), the credential environment variable NAME, and the test seam that points the provider at a local stub (e.g. a base-URL variable); the exact text of the "no search provider configured - give a link to `ingest_url`" answer; (b) the folder, project-relative and as `<root>\<folder>` for a corpus root (`--ingest <url> <root>`); the provenance header's exact lines (source URL, fetch date and its format) for a `.md` capture AND how a `.pdf` capture carries provenance; (c) committed or ignored, and which `.gitignore` files carry it (the kit's, the one `new-project.ps1` writes); (d) the cache shape, or "no cache"; and what happens to pages already in the folder not chosen (see Open questions "S81 existing captures").
- **Acceptance:** DESIGN `## Contracts` holds one contract citing R61 that pins (a)-(d) and the items in step 3 with worked examples, applied by the owner; this task's report names its id. Until then T81.2-T81.10 are BLOCKED.
- **Depends on:** none.
- **Context:** R61 verbatim (OPEN part): "to be decided in `/design` before any build: (a) the provider, or none; (b) the capture folder, `docs/web` or `docs/sources`; (c) committed or ignored; (d) what a direct-link answer cache looks like, if any." S81 Out of scope: "choosing the provider, the folder, committed-or-ignored or the cache shape (`/design`)". S81 Dev notes: "the contract id and the exact folder come from the `/design` decision - do not hard-code either before it lands." Today: `local-tools\Rag.cs` `WebDir = Path.Combine(DocsRoots[0], "web")`; `WebSearchAsync` scrapes `https://html.duckduckgo.com/html/` (`a.result__a`); the `.md` header is only `# Source: <url>` (no date); a PDF is written raw with no header.

### [x] T81.2 - `ingest_url` writes ONE file into the R61 contract's capture folder with the contract's provenance header (source URL, fetch date); a stub-server case proves it and that no search request reaches the stub   (Story S81)
- **Goal:** a known link is fetched and persisted with provenance, no search involved (S81 Behavior "Direct link"; AC1).
- **Touches:** `local-tools\Rag.cs` (`WebDir`, `IngestUrlAsync`), `local-tools\Program.cs` (only if the `--ingest` door's comment names `docs\web`), `test-kit.ps1` (new case(s) in the `-- server --` block after "CLI --ingest targets the GIVEN root"; that case's `web` folder assertion follows the contract's folder).
- **Do:**
  1. Read the R61 contract's id and its (b) folder and header lines (T81.1). Do not hard-code `web` or `sources` beyond what the contract says.
  2. `WebDir` = `<DocsRoots[0]>\<contract folder>`; the `.md` capture starts with the contract's header lines (source URL, fetch date in the contract's format); a `.pdf` capture carries provenance exactly as the contract pins. The returned message names the written path.
  3. Case: `T81.2 S81 AC1 (direct link): local-tools.exe --ingest <stub url> <sandbox root> writes ONE file into <root>\<contract folder> whose header carries the stub URL and today's fetch date, and the stub saw exactly one GET for that path and no search request` - stub = a loopback `System.Net.Sockets.TcpListener` on port 0 serving a fixed HTML page and logging each request line (the pattern used near the `TcpListener` cases in `test-kit.ps1`). No real web.
  4. SEED, shown FAILING and then restored: drop the fetch-date line from the header.
  5. `dotnet build local-tools\local-tools.csproj -c Release`, then `powershell -NoProfile -ExecutionPolicy Bypass -File .\test-kit.ps1 -Only "T81\.2|CLI --ingest|local-tools builds"` (NOT `-SkipBuild`: these are server cases) prints `0 failed`.
- **Acceptance:** the `T81.2` case passes and failed against its seed; "CLI --ingest targets the GIVEN root" still passes.
- **Depends on:** T81.1.
- **Context:** R61 ("Captured pages land in ONE folder with provenance (source, date)"), per the R61 contract (id from T81.1). S81 AC1 verbatim: "`ingest_url` on the stub link writes ONE file into the chosen capture folder whose header carries the source URL and the fetch date; no search request reaches the stub." Today `IngestUrlAsync` writes `web/<slug>.md` with `# Source: <url>` only; `Slug(url)` = sanitized URL + 8-hex SHA1. `--ingest <url> <root>` is the CLI door `dad corpus ingest` uses. A C# change needs the build and, before use, a re-run of `install.cmd` (T81.9). ASCII only, LF.

### [x] T81.3 - `web_search` through the R61 contract's provider: provider "none" returns the contract's "no search provider configured - give a link to `ingest_url`" answer; the credential is read from the contract's environment variable NAME; no DuckDuckGo HTML endpoint remains in the source   (Story S81)
- **Goal:** search no longer rests on scraping DuckDuckGo's HTML (S81 Behavior "Search without scraping"; AC2).
- **Touches:** `local-tools\Rag.cs` (`WebSearchAsync`, the class comment naming DuckDuckGo), `local-tools\Tools.cs` (the `web_search` description "Keyless DuckDuckGo web search"; the `ingest_url` description "a reference you found via web_search" -> link-first wording), `test-kit.ps1` (new cases after the T81.2 case).
- **Do:**
  1. Read the R61 contract (T81.1): provider or "none", its selection, its request / response shape and cited source, the variable NAME, the stub seam, the exact "none" answer text. Nothing about the provider is guessed beyond the contract; if the contract leaves the response shape open, STOP and ask.
  2. Remove the `html.duckduckgo.com` request and the `a.result__a` / `uddg=` parsing. With "none" (or the contract's default) return the contract's answer text verbatim. With a provider, read the credential with `Environment.GetEnvironmentVariable("<NAME>")` only - never from a file - and return title + URL lines as today.
  3. Cases: a. `T81.3 S81 AC2 (no scrape): local-tools source holds no duckduckgo.com URL and no result__a selector` (static read of `local-tools\*.cs`; runs under `-SkipBuild`). b. `T81.3 S81 AC2 (none): with the provider set to none, an MCP tools/call of web_search returns the contract's 'no search provider configured' answer` (drive it with the `Get-McpToolList` stdio pattern plus a `tools/call`). c. Only if (a) names a provider: `T81.3 S81 AC2 (stub provider): with the credential variable set to a dummy value and the seam pointed at a loopback stub, web_search returns the stub's results`.
  4. SEED, shown FAILING and then restored: re-add the DuckDuckGo URL string (case a); change one word of the "none" answer (case b).
  5. `dotnet build local-tools\local-tools.csproj -c Release`, then `.\test-kit.ps1 -Only "T81\.3|MCP server advertises|expected tool list matches Tools.cs"` prints `0 failed`.
- **Acceptance:** the `T81.3` cases pass and each failed against its seed; no DuckDuckGo HTML endpoint is in `local-tools\`.
- **Depends on:** T81.2 (both edit `Rag.cs` and `test-kit.ps1`; run one after the other).
- **Context:** R61 ("a search, when one is needed, does not rest on scraping DuckDuckGo's HTML ... any provider that needs a credential holds it by NAME only (an environment variable, never a file in the repository)"), per the R61 contract (id from T81.1). S81 AC2 verbatim: "`web_search` makes no request to a DuckDuckGo HTML endpoint (a case reading the server source finds none); with provider "none" it returns the "no search provider configured" answer; with the stub provider and the credential variable set it returns the stub's results." The dummy credential in a case is a plain word, never a real-key shape (the secret scanner). Tool NAMES stay `web_search` and `ingest_url` (AC5). ASCII only, LF.

### [x] T81.4 - offline and no-credential behaviour: with the network unreachable or the credential variable unset, `web_search` and `ingest_url` say so and exit cleanly, no error text carries the variable's value, and `scan-secrets.ps1` passes on the repository and `docs\`   (Story S81)
- **Goal:** the kit works offline and without a key, as today, and never echoes a credential (S81 Behavior "Offline stays"; AC3).
- **Touches:** `local-tools\Rag.cs` (the `catch` texts of `IngestUrlAsync` / `WebSearchAsync` - today they append `e.Message`), `test-kit.ps1` (new cases after the T81.3 cases).
- **Do:**
  1. Read the R61 contract (T81.1) for the no-credential answer (the provider is skipped, per the contract) and the variable NAME.
  2. Error text names the condition (offline, no credential, provider error) and never includes the variable's value or a request URL carrying it.
  3. Cases: a. `T81.4 S81 AC3 (no credential): with the credential variable unset, web_search answers without the provider and without error` (only meaningful if (a) names a provider; with "none" it asserts the "none" answer). b. `T81.4 S81 AC3 (no value in errors): with the variable set to a sentinel word and the seam pointed at a closed loopback port, the web_search answer does not contain the sentinel`. c. `T81.4 S81 AC3 (offline): ingest_url on an .invalid host returns a clean "could not fetch" answer and the server keeps answering tools/list`. d. `T81.4 S81 AC3 (secrets): scan-secrets.ps1 -Path passes on the kit root and on docs`.
  4. SEED, shown FAILING and then restored: append the variable's value to the provider error text (case b).
  5. `dotnet build ...`, then `.\test-kit.ps1 -Only "T81\.4|scan-secrets|credential"` prints `0 failed`.
- **Acceptance:** the `T81.4` cases pass, case b failed against its seed, and the existing scan-secrets cases still pass.
- **Depends on:** T81.3.
- **Context:** R61 ("the kit works offline without it, as today"), per the R61 contract (id from T81.1). S81 AC3 verbatim: "with the credential variable unset, `web_search` answers without the provider and without error text that contains a value; the secret scan passes on the repository and the docs (`scan-secrets.ps1`)." CLAUDE.md Secrets: names only, never values, in docs or output. ASCII only, LF.

### [x] T81.5 - ONE capture folder: no tool or kit script writes into the folder the R61 contract did not choose, the `.gitignore` rule follows decision (c), and the scripts and agents that name the capture folder name the chosen one   (Story S81)
- **Goal:** two capture folders with no stated rule become one (S81 Behavior "One folder"; AC4; the two items deferred from T46.7).
- **Touches:** `.gitignore` (kit) and the `.gitignore` `new-project.ps1` writes, per (c); `source-stats.ps1`, `source-tier.ps1` (they read `docs\web` today), `global\agents\research-agent.md`, `global\commands\research.md` (naming the folder only - S81 Out of scope allows nothing more), `test-kit.ps1` (new cases; the "T46.7 source-stats finds an ingest_url page in docs/web" case follows the contract).
- **Do:**
  1. Read the R61 contract (T81.1): (b) the folder, (c) committed or ignored, and the rule for pages already in the other folder.
  2. Point every writer at the chosen folder; readers follow the contract's rule for the other folder (read-only legacy, or not at all).
  3. Cases: a. `T81.5 S81 AC4 (one folder): no file of local-tools\*.cs, source-stats.ps1 or source-tier.ps1 writes into the folder not chosen` (static: no write call with that folder). b. `T81.5 S81 AC4 (gitignore): in a sandbox git repo made by new-project.ps1, a file in the chosen folder is <committed|ignored> exactly as decision (c) says` (`git check-ignore`).
  4. SEED, shown FAILING and then restored: flip the `.gitignore` line (case b).
  5. `.\test-kit.ps1 -SkipBuild -Only "T81\.5|T46\.7|source-stats|source-tier|uninstall\.ps1 lists every|frontmatter"` prints `0 failed`; a `global\` edit needs a re-run of `install.cmd` (T81.9).
- **Acceptance:** the `T81.5` cases pass, case b failed against its seed, and the T46.7 source-stats case passes against the chosen folder.
- **Depends on:** T81.4.
- **Context:** R61 ("Captured pages land in ONE folder ... the design states whether that folder is committed or ignored"), per the R61 contract (id from T81.1). S81 AC4 verbatim: "no tool writes into the folder not chosen; the chosen folder is committed or ignored exactly as decision (c) says (a `.gitignore` case)." S81 Data: "`docs/SOURCES.md` conventions if (b) is `docs/sources`". Out of scope: any change to the research agents' flow beyond naming the new capture folder. ASCII only, LF.

### [x] T81.6 - the direct-link answer cache exactly as decision (d) pins it - or, when (d) says "no cache", a case that pins no cache file is written   (Story S81)
- **Goal:** a cache exists only if (d) says so, in the shape (d) pins (S81 Behavior "One folder", last sentence). CONDITIONAL: the Do depends on (d).
- **Touches:** if (d) pins a cache: `local-tools\Rag.cs` (where the contract puts it) and `test-kit.ps1`; if (d) says no cache: `test-kit.ps1` only.
- **Do:**
  1. Read the R61 contract's (d) (T81.1).
  2. (d) = no cache: case `T81.6 S81 (no cache): after two local-tools.exe --ingest runs of the same stub link the sandbox root holds only the capture file(s) and the index, no cache file`. SEED: write a stray cache file in `IngestUrlAsync`; shown FAILING, restored.
  3. (d) = a cache: implement the shape and the contract's worked example as case `T81.6 S81 (cache): <the contract's worked example>`; seed by breaking the key or the expiry rule the contract pins. If the contract's example does not settle a behaviour, STOP and ask.
  4. `dotnet build ...` (if Rag.cs changed), then `.\test-kit.ps1 -Only "T81\.6|T81\.2|CLI --ingest"` prints `0 failed`.
- **Acceptance:** the `T81.6` case passes and failed against its seed.
- **Depends on:** T81.5.
- **Context:** R61 OPEN (d): "what a direct-link answer cache looks like, if any", per the R61 contract (id from T81.1). S81 Behavior: "A direct-link answer cache exists only if (d) says so, in the shape (d) pins." Stub = loopback `TcpListener`, no real web. ASCII only, LF.

### [x] T81.7 - the advertised tool list still names `web_search` and `ingest_url` and no built-in web tool, and `--reindex` still passes   (Story S81)
- **Goal:** the rework changed behaviour, not the server's surface (S81 AC5).
- **Touches:** `test-kit.ps1` (one new case in the `-- server --` block after "this suite's expected tool list matches Tools.cs").
- **Do:**
  1. Case: `T81.7 S81 AC5 (tool list): tools/list names web_search and ingest_url and no WebSearch or WebFetch, hybrid off and on` (reuse `Get-McpToolList`).
  2. SEED, shown FAILING and then restored: rename `ingest_url` in `Tools.cs` (rebuild for the seed and again after restoring).
  3. `dotnet build ...`, then `.\test-kit.ps1 -Only "T81\.7|MCP server advertises|HYBRID mode exposes|expected tool list matches Tools.cs|CLI --reindex"` (NOT `-SkipBuild`: the MCP-server cases need the build) prints `0 failed`.
- **Acceptance:** the `T81.7` case passes and failed against its seed; "MCP server advertises the expected tools" (8 tools, 9 with hybrid) and "CLI --reindex on an empty folder exits 0" pass.
- **Depends on:** T81.6.
- **Context:** R61 ("Nothing in this requirement changes the rule that web tools are the `local-tools` ones and not the built-in WebSearch / WebFetch"), per the R61 contract (id from T81.1). S81 AC5 verbatim: "the MCP server's advertised tool list still names `web_search` and `ingest_url` and no built-in web tool; `--reindex` still passes." ASCII only, LF.

### [x] T81.8 - the documents say how to ground: the template CLAUDE.md "Web / grounding" text, README, GUIDE and CHEATSHEET state link-first grounding, the capture folder and the credential variable NAME   (Story S81)
- **Goal:** a reader knows to give a link first, search when needed, where captures go and which variable holds a key (S81 Behavior "The documents"; AC6).
- **Touches:** `templates\generic\CLAUDE.md` (its "Web / grounding" bullets; any other `templates\**\CLAUDE.md` holding the same text), `README.md`, `docs/GUIDE.md`, `CHEATSHEET.md`, `test-kit.ps1` (one new case).
- **Do:**
  1. Read the R61 contract (T81.1): the folder, the variable NAME (or "none"), the "none" answer.
  2. Each document states: give `ingest_url` the link when the source is known; `web_search` only when needed (and what it says with no provider); captures land in `<chosen folder>` with a source/date header; the key lives in the environment variable `<NAME>` - the NAME only, never a value. Replace "Keyless DuckDuckGo" wording wherever it appears.
  3. Case: `T81.8 S81 AC6 (docs): README, GUIDE and CHEATSHEET each name ingest_url link-first, the chosen capture folder and the credential variable NAME, and none says DuckDuckGo`.
  4. SEED, shown FAILING and then restored: remove the folder name from CHEATSHEET.
  5. `.\test-kit.ps1 -SkipBuild -Only "T81\.8|ASCII-only|line endings are consistent|placeholder preserved in ALL"` prints `0 failed`.
- **Acceptance:** the `T81.8` case passes and failed against its seed; every edited file is ASCII and LF.
- **Depends on:** T81.7.
- **Context:** R61, per the R61 contract (id from T81.1). S81 AC6 verbatim: "README, GUIDE and CHEATSHEET each state link-first grounding, the capture folder and the credential variable NAME." S81 Behavior: "CLAUDE.md template text, README, GUIDE and CHEATSHEET say how to ground: link first, search when needed, where captures go, which variable holds a key." The kit's own root `CLAUDE.md` is not listed by S81 (Open questions "S81 kit CLAUDE.md"). ASCII only, LF.

### [x] T81.9 - [human] the owner re-runs `install.cmd` and, in a real session, gives `ingest_url` one known link and asks `web_search` one question; the capture's folder and header and the search answer are written into this task's report   (Story S81)
- **Goal:** the installed server does what the suite proved on stubs, against the real web (no suite case may reach it - S81 Acceptance).
- **Touches:** nothing in the repo (RECIPES.md only if a command needed a new syntax).
- **Do (the owner):**
  1. Deploy per the kit's install practice and re-run `install.cmd` (the C# server and `global\` changed).
  2. In a scratch project: `ingest_url` on one public link -> one file in the chosen folder with the URL and today's date in its header. `web_search` one query -> the provider's results, or the contract's "no search provider configured" answer when (a) is "none". With the credential variable unset (if (a) names a provider) the answer says so with no value in it.
- **Acceptance:** the report records the file path and its header lines and the `web_search` answer's first lines, with no credential value in it.
- **Depends on:** T81.8.
- **Context:** R61, per the R61 contract (id from T81.1). CLAUDE.md: "After editing them or the C# server, re-run `install.cmd`." Never record a key value anywhere (CLAUDE.md Secrets).
- **Result (owner run 2026-12-16, recorded by the audit; the tick is the owner's):** deployed 0.66.2 and installed (Hybrid on Basalt). `ingest_url https://www.tonyrobbins.com/` in a scratch project (`D:/scratch/ingesturl`) wrote `docs/sources/https---www-tonyrobbins-com-e25fe15c.md` (6,573 bytes); header lines `# Source: https://www.tonyrobbins.com/` and `Fetched: 2026-12-16`; index rebuilt, 70 chunks across 8 files; no ledger row (by C13 design). `web_search` with `EXA_API_KEY` unset answered `web_search: no search provider configured - give a link to ingest_url. (EXA_API_KEY is not set.)` - no value in it. NOT run: a real Exa search (no key set).

### [x] T81.10 - [e2e] the built server end to end over MCP stdio: one `tools/call` of `ingest_url` on a stub link lands one provenance-headed file in a sandbox project's chosen folder, then `search_datasheets` finds it, and one `tools/call` of `web_search` answers per the contract; plus the S81 CHANGELOG paragraph   (Story S81)
- **Goal:** the story is reachable through the real entry point - the MCP tools an agent calls - not only through `Rag` methods (S81 AC1-AC3 together), and 0.66.0 records S81 (CLAUDE.md CHANGELOG rule).
- **Touches:** `test-kit.ps1` (one case in the `-- server --` block after the T81.7 case), `CHANGELOG.md` (an S81 paragraph in `## 0.66.0 - in progress`).
- **Do:**
  1. Case: `T81.10 S81 [e2e]: with LOCALTOOLS_DOCS_DIR on a sandbox project's docs, tools/call ingest_url on a loopback stub link writes one file with the provenance header into the chosen folder, tools/call search_datasheets returns a passage from it, and tools/call web_search returns the contract's answer (none) or the stub provider's results` (the `Get-McpToolList` stdio pattern, extended with `tools/call`; the env override goes to the child only).
  2. SEED, shown FAILING and then restored: point `WebDir` at the folder not chosen.
  3. CHANGELOG: the S81 paragraph - the R61 contract id, the folder and committed/ignored rule, the provider (or none) and the variable NAME, cases added, the T81.9 result, the Story test's count and time - before the story-level close.
  4. `dotnet build ...`, then `.\test-kit.ps1 -Only "T81\.|MCP server advertises|CLI --reindex|CLI --ingest|ASCII-only|VERSION is semver|version banner matches"` prints `0 failed`; the story-level close runs the Story test (`S81\b|T81\.` plus the Fast test pattern) - note the Story test runs `-SkipBuild`, so the server cases are proven here and by the full suite at the end of the epic.
- **Acceptance:** the `T81.10` case passes and failed against its seed, every `T81.` case passes, and the S81 CHANGELOG paragraph is in `## 0.66.0 - in progress`.
- **Depends on:** T81.9 (the paragraph carries its result); `## 0.66.0 - in progress` opened by S77.
- **Context:** R61, per the R61 contract (id from T81.1). S81 Acceptance: "fixtures = a local stub HTTP server and a sandbox project; no suite case reaches the real web." The MCP tools/list helper `Get-McpToolList` sits in `test-kit.ps1` before "MCP server advertises the expected tools". ASCII only, LF.

