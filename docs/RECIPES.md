# Proven recipes - <project>
<!-- Commands that actually WORKED on THIS machine, with enough context to reuse them. Indexed by
     local-tools, so any agent can `search_datasheets` for the correct syntax instead of guessing
     (different models guess shell syntax differently - this is the antidote).
     RULES for agents:
     - CONSULT first: before an unfamiliar shell operation, search this doc for a proven pattern.
     - RECORD on success: append an entry when a NEW command works, or when a command FAILED and you
       found the syntax that works (record the fix, note the trap). Do NOT log routine re-runs of
       commands already listed - update the existing entry instead.
     - Keep entries small and generic (placeholders like <file>); no secrets/tokens ever.
     - Reindex (`index_datasheets`) after adding entries. -->

## Shell: Windows PowerShell 5.1 unless marked otherwise

### Example entry (delete once real ones exist)
- **Command:** `dotnet test <proj> --filter "FullyQualifiedName~<TestClass>" --nologo`
- **Does:** runs a single test class instead of the whole suite.
- **When:** verifying one story's tests quickly.
- **Gotcha:** the filter operator is `~` (contains), not `=`; quote the whole filter in PowerShell.
- **Verified:** <YYYY-MM-DD>, <model>

## Kit-seeded: PowerShell 5.1 traps (verified; do not delete)
<!-- These are NOT examples. Each one is a command that a model wrote, that PARSED, and that then
     failed on a real run of this kit. They ship pre-loaded because every project rediscovers them
     otherwise, and because the failure mode is always the same: PS 5.1 accepts the syntax and
     misbehaves at runtime, so "it ran" is not evidence. Append project-specific entries above. -->

- **Command:** `powershell -NoProfile -Command "Test-Path -LiteralPath 'C:\path'"` to test existence;
  `2>/dev/null` under bash, `2>$null` under PowerShell - **never `2>nul`**
- **Does:** checks whether a path exists, or discards stderr, without hiding the outcome.
- **When:** any "does this directory/file exist yet" probe.
- **Gotcha:** `2>nul` is cmd.exe syntax. Under the Bash tool it silences NOTHING - it redirects stderr into
  a FILE named `nul`, so you get empty output and no error text and cannot tell "missing" from "empty".
  A real run looped `dir "...\src" 2>nul` **920 times** on this and had to be killed by hand; it also left
  28 zero-byte files named `nul` across the project, including inside `.git\objects\`, and `nul` is a
  reserved device name on Windows so those are awkward to delete. The kit's PreToolUse hook
  (`dad-loopguard`) now blocks this command shape outright.
- **Verified:** 2026-08-22, Opus

- **Command:** delete a stray `nul` with `[System.IO.File]::Delete("\\?\C:\full\path\nul")`
- **Does:** removes a file whose name is a reserved Windows device name.
- **When:** cleaning up after a `2>nul` under bash (see above).
- **Gotcha:** `Remove-Item -LiteralPath "C:\...\nul"` FAILS with *"because it does not exist"* - PowerShell
  resolves `nul` as the NUL DEVICE, not as your file, so it cannot see it at all. `Get-ChildItem -Filter nul`
  still ENUMERATES them fine; it is only the by-path operations that break. The `\\?\` prefix bypasses
  Win32 path parsing and must be given the FULL path (an 8.3 short path like `KOVERM~1` will not resolve).
- **Verified:** 2026-08-22, Opus

- **Command:** `git commit -F <msgfile>` (write the message with `[System.IO.File]::WriteAllText`)
- **Does:** commits with a multi-line message.
- **When:** any commit message longer than one line.
- **Gotcha:** `git commit -m @'...'@` with a here-string MANGLES the message. PS 5.1 re-splits native
  arguments, and a `"X":` inside the text became a path - `fatal: Invalid path 'X:/...'`. There is no
  quoting that reliably fixes it; use a file.
- **Verified:** 2026-08-21, Opus

- **Command:** `[System.IO.File]::WriteAllText($p, $t, (New-Object System.Text.UTF8Encoding($false)))`
- **Does:** writes UTF-8 with NO byte-order mark.
- **When:** any `.json`, and any file another tool parses.
- **Gotcha:** `Set-Content -Encoding UTF8` writes a BOM in 5.1, and Node/Claude Code chokes on a BOM in
  `settings.json` / `.mcp.json`. Also: `[System.IO.File]` resolves relative paths against .NET's own
  working directory, which `Set-Location` does NOT change - always pass an absolute path.
- **Verified:** 2026-08-21, Opus

- **Command:** `$n = 16; if ($cond) { $n = 8 }` then use `"...$n..."`
- **Does:** picks a value for use inside a string or a native command line.
- **When:** building a command line from a condition.
- **Gotcha:** `$((if ($cond) { 8 } else { 16 }))` fails with *"The term 'if' is not recognized"* - `if`
  cannot sit in expression position in 5.1. A multi-line `$x = if (...) {}` + newline `elseif` PARSES
  and then fails at runtime, which is worse. Resolve the value on its own line first.
- **Verified:** 2026-08-21, Opus

- **Command:** `$items = @(Get-Something ...)` before touching `.Count`
- **Does:** guarantees an array.
- **When:** any count/emptiness check on a command's output.
- **Gotcha:** a single result unrolls to a scalar, so `.Count` is `$null` and `-gt 0` is false - the
  one-item case silently reports zero. Wrap at the CALL SITE, not inside the function.
- **Verified:** 2026-08-21, Opus

- **Command:** `if ($p -and (Test-Path -LiteralPath $p)) { ... }`
- **Does:** existence check that tolerates an unset path.
- **When:** any path that came from a config value or a regex capture.
- **Gotcha:** `Test-Path ""` THROWS rather than returning false, and `Join-Path` throws on a
  non-existent drive letter. Guard for empty before either.
- **Verified:** 2026-08-21, Opus

- **Command:** match captured output with `-match 'no\s+such\s+file'`, never `-match 'no such file'`
- **Does:** finds a phrase in a command's output reliably.
- **When:** checking whether a build/test/git command reported a particular error.
- **Gotcha:** output captured from a native command is HARD-WRAPPED at the console width, so a phrase you
  are matching can arrive with a newline in the middle of it. A literal-space regex then silently fails
  and you conclude the error was not there. Use `\s+` between words. Same applies to matching phrases in
  hard-wrapped markdown.
- **Verified:** 2026-08-21, Opus

- **Command:** put `[CmdletBinding()]` above `param(...)` in every script
- **Does:** makes a mistyped parameter name a hard error.
- **When:** always, for any script that takes parameters.
- **Gotcha:** a plain `param()` block is not an ADVANCED function, so PowerShell silently drops unmatched
  arguments into `$args` and runs with the DEFAULTS. `script.ps1 -Path C:\x` where the parameter is
  actually `-ProjectDir` ran against `.` - the current directory - and wrote files into the wrong folder.
  It does not warn.
- **Verified:** 2026-08-21, Opus

- **Command:** name a type holder `$tVar`, never `$V`, when a loop in the same scope uses `$v`
- **Does:** keeps two variables actually separate.
- **When:** any script with short variable names, especially AST/reflection code.
- **Gotcha:** PowerShell variable names are CASE-INSENSITIVE - `$V` and `$v` are ONE variable. A type
  stored in `$V` is silently overwritten by `foreach ($v in ...)`, and the failure surfaces far away as
  a bizarre cast error ("cannot convert VariableExpressionAst to type System.Type").
- **Verified:** 2026-08-21, Opus

- **Command:** `<cmd-a>; if ($?) { <cmd-b> }`
- **Does:** runs B only when A succeeded.
- **When:** chaining a build to a test, or a stage to the next.
- **Gotcha:** `&&` and `||` are a PARSER ERROR in 5.1 (they work in PowerShell 7). Models write them
  constantly. `;` alone runs B even when A failed.
- **Verified:** 2026-08-21, Opus
- **Command:** in the shell use `D:/proj/src` or a relative path - never `D:\proj\src`
- **Does:** creates/addresses a path without it collapsing.
- **When:** any mkdir / redirect / path arg from the Bash tool.
- **Gotcha:** bash EATS backslashes, so `mkdir "D:\proj\src"` makes ONE dir literally named `Dprojsrc` in the CWD. A real run left four such junk dirs. Forward slashes or relative paths survive; the Write tool avoids the shell entirely.
- **Verified:** 2026-08-27, Opus

- **Command:** `claude -p "Run the bash command: echo hi" --allowedTools "Bash(echo hi)" --max-turns 3 < /dev/null` from a scratch dir whose `.claude/settings.json` registers a `PreToolUse` hook with `"command": "cat > D:/scratch/payload.txt"`
- **Does:** captures the REAL PreToolUse hook payload (raw stdin) from the installed Claude Code binary.
- **When:** measuring what a hook payload actually carries (R37c: vendor docs are a hypothesis).
- **Gotcha:** hook commands run under a bash-like shell here, so use forward-slash paths (`cmd /c more > D:\x` and backslash PowerShell paths wrote nothing); `< /dev/null` avoids a 3s stdin wait; a failed hook is SILENT - always check the capture file exists. T9.5 measurement (claude 2.1.285, 2026-09-29): payload keys = session_id, transcript_path, cwd, prompt_id, permission_mode, effort, hook_event_name, tool_name, tool_input, tool_use_id - `cwd` IS present (absolute Windows path, backslashes), so T9.2 proceeds. Not measured: `cwd` after an in-session `cd` or when launched from a subdirectory - resolve the project defensively (walk up to `docs`/`grades`), do not assume cwd is the root.
- **Verified:** 2026-09-29, Sonnet 5.5

- **Command:** `powershell -NoProfile -Command '$r = Invoke-RestMethod -Uri http://localhost:11434/api/show -Method Post -Body (@{model="qwen3-14b-cc"} | ConvertTo-Json) -ContentType "application/json" -TimeoutSec 15; $r.parameters; $r.model_info.PSObject.Properties | Where-Object { $_.Name -match "context|architecture" } | ForEach-Object { $_.Name + " = " + $_.Value }'`
- **Does:** reads what the local Ollama reports for a model: `parameters` (holds the configured `num_ctx`) and `model_info` (`general.architecture`, `<arch>.context_length` = the model's own maximum). The served context is the LOWER of `num_ctx` and `<arch>.context_length` (C4a OPEN-4(b), decided 2026-10-03).
- **When:** checking or deriving the context Ollama really serves for a `-cc` model; the `<ctx>` source for the S24 WARN.
- **Gotcha:** `/api/show` replies with a very large JSON (the whole licence text), so parse it - do not dump it. A `python` one-liner failed here (Python is not installed); Invoke-RestMethod parses it natively in 5.1. Read-only: it changes nothing. Needs Ollama up (it returns nothing and times out when it is down).
- **Verified:** 2026-10-03, Sonnet 5.5 (Ollama 0.35.0: qwen3-14b-cc -> `num_ctx 65536`, `qwen3.context_length = 40960`)

- **Command:** `./dad.cmd close-unit -Id T52.2 -Title "the kit commits as DrDad at drdad-local"` (from Git Bash, in the kit repo)
- **Does:** closes a unit with the REPO's scripts; in this repo the bare `dad` resolves to the installed copy.
- **When:** every close while working on the kit itself.
- **Gotcha:** up to 0.61.0 a `-Title` holding `<`, `>`, `&` or `|` broke: `dad.cmd` handed its arguments on through `call`, cmd.exe parsed them a second time, and a title holding `<drdad@local>; ...` reached `close-unit.ps1` as broken arguments (`MissingArgument`, nothing ticked or committed). Since T46.23 (0.62.0) `dad.cmd` hands the tail on as typed: a QUOTED title that contains a space may hold `< > ; & | ( ) , = ! ^ %`. Still not safe: one of `& | < >` in an argument with NO space, from PowerShell or Git Bash (those shells quote only arguments that contain whitespace, so the outer cmd.exe acts on the character before any script runs). The INSTALLED `dad` keeps the old behaviour until `install.cmd` is re-run.
- **Verified:** 2026-11-25, Fable 5.2 (old dad.cmd: failed with the angle brackets, worked without; new dad.cmd: `-Title "50% of (it) & more! a^b <x> | y"` committed exactly, from cmd.exe, PowerShell 5.1 and Git Bash, on a fixture project)

- **Command:** `powershell -NoProfile -ExecutionPolicy Bypass -File .\_tmp\run-cases.ps1 -Only "S47|ratchet"` where `run-cases.ps1` copies `test-kit.ps1` to `%TEMP%`, inserts `if ($name -notmatch $env:DAD_ONLY) { return }` as the first line of `function Test-Case`, replaces `$kit = $PSScriptRoot` with the repo path, and runs the copy with `-SkipBuild`
- **Does:** runs only the suite cases whose NAME matches a regex, in seconds instead of the full 15-35 minutes; the real `test-kit.ps1` is never changed.
- **When:** iterating on one change. The full, unfiltered suite is still the gate (close-unit runs it at every story close).
- **Gotcha:** `_tmp\` is swept at every story close (files over an hour old), so the helper has to be put back; never write log files into the repo's `_tmp\` during a run - the secret scan inside the package-kit case throws on a file another process holds open. Cases that need the built `local-tools.exe` SKIP under `-SkipBuild`.
- **Verified:** 2026-11-24, Fable 5.2

- **Command:** `ingest_url` on `https://app.unpkg.com/<package>@<version>/files/<path>` (for example `https://app.unpkg.com/@fission-ai/openspec@2.2.0/files/dist/core/specs-apply.js`)
- **Does:** fetches a source file of a published npm package WHOLE, placeholders in angle brackets included.
- **When:** research needs the text of a code file. `https://raw.githubusercontent.com/<org>/<repo>/<ref>/<path>` works for prose and config, but `ingest_url` strips anything in angle brackets and CUTS the file at the first HTML-looking tag in a comment (a TypeScript file arrived truncated mid-function).
- **Gotcha:** the unpkg file is the BUILD of a released version, not `main`; say which version a statement rests on. `ingest_url` also writes its raw fetch under `docs/web/` (T46.7) - in this repo those files are not ASCII and fail the suite; move them out and reindex. Do not fetch commit-API pages (they list e-mail addresses).
- **Verified:** 2026-11-25, Fable 5.2 (OpenSpec 2.2.0: the unpkg copy of specs-apply.js was complete where the raw GitHub fetch stopped near line 733)

### Refresh the installed kit copy in D:\Tools (package, then repoint the version link)
- **Command:** from the repo, Git Bash: `powershell -NoProfile -ExecutionPolicy Bypass -File ./package-kit.ps1 -Folder -OutDir D:/Tools` (and once more without `-Folder` for the .zip), then `cmd //c "rmdir D:\\Tools\\DrDad && mklink /D D:\\Tools\\DrDad DrDad-v<x>"`.
- **Does:** writes `D:\Tools\DrDad-v<x>` (and `.zip`) from the committed tree, and points the `D:\Tools\DrDad` SYMBOLIC link at it; the old version folder stays as the rollback.
- **When:** after a release (VERSION bumped, full suite 0 failed). Then the OWNER runs `D:\Tools\DrDad\install.cmd` - it builds local-tools.exe in the new folder (the package carries no build output) and rewrites settings.
- **Gotcha:** `package-kit` names the folder from VERSION, and the current version's folder is file-locked by any running session's local-tools.exe - bump VERSION instead of overwriting it. `rmdir` on the link removes only the link, never the target's contents. In Git Bash the `cmd` switches need `//c` and doubled backslashes. Until install.cmd runs, the new folder has no local-tools.exe, so a new kit session's MCP server will not start.
- **Verified:** 2026-11-30, Opus 5.5 (0.63.0 -> 0.63.1)

### Does the page MOVE? (dad motion-check, R56 / C8)
- **Command:** `dad motion-check <url-or-file.html> -ProjectDir <project> [-Frames 4] [-IntervalMs 1500] [-SettleMs 1000] [-Selector <css>] [-Out <dir>] [-Browser auto|edge|chrome|<path.exe>]`
- **Does:** loads the page ONCE in a headless Edge or Chrome, captures `-Frames` frames over time from that single load, scores each pair by the share of changed pixels, and says MOVING or STATIC against the minimum (0.05% unless `docs\STYLE.md` `## Motion` holds a `- Motion check minimum: <n>%` line); then emulates `prefers-reduced-motion: reduce` on the same page and captures two reduced-motion frames; writes the frames, `contact-sheet.png` and `summary.json` to `<project>\_tmp\motion-check\<yyyyMMdd-HHmmss>\` (or `-Out`). `-Selector <css>` clips every frame to the first matching element.
- **When:** a `[feel]` unit - ux-agent's review of a surface that should move, qa-agent's acceptance of a feel story, a `/proto` look at the motion before it is recorded. A single screenshot cannot show motion; this can.
- **Gotcha:** exit 0 MOVING (or STATIC while STYLE.md declares no motion), exit 1 STATIC and STYLE.md declares motion, exit 2 a bad call (a wrong argument, a `-Selector` that matches nothing, a bad `Motion check minimum` line), exit 3 no browser found or it did not start, exit 4 any other failure (the navigation, the protocol, the file system). Exit 3 and exit 4 mean UNVERIFIED and are never a pass. Exit 1 only when STYLE.md declares motion (a `- Kind:` line that is not `no motion`, `static` or a placeholder). Needs Edge or Chrome. The page must be reachable: start the app first - a refused address is exit 4. At the start of every run it stops the browsers an earlier killed run left behind, found by the `dad-motion-` profile name on their command line and nothing else (never a browser you started); do not run two at once, they sweep each other.
- **Verified:** 2026-11-30, Sonnet 5.5 (Edg/158.0.4370.45: `sway.html` about 0.098% / 0.1352% / 0.1602% MOVING at the default minimum, STATIC exit 1 under `Motion check minimum: 2%`)

### Seed a defect in a kit file, run ONE case, restore it byte-identical (qa seeding)
- **Command:** a `.ps1` harness written with the Write tool into the scratchpad and run from Git Bash as `powershell -NoProfile -ExecutionPolicy Bypass -File <harness.ps1> -Seeds a,b,c`. Per seed: copy the file to a backup once, `[System.IO.File]::WriteAllText($target, $seeded, (New-Object System.Text.UTF8Encoding($false)))`, run `test-kit.ps1 -SkipBuild -Only "<case name>"`, and in `finally` `[System.IO.File]::Copy($backup, $target, $true)`; then print `(Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash` beside the backup's.
- **Does:** shows a case FAILING against a seeded defect and proves the restore by sha256 - about 1 s per seed for a static case, the seeds one after another (never two suite runs at once).
- **When:** qa has to show that a new or extended case can fail (CLAUDE.md, validation gate), with several seeds in a row.
- **Gotcha:** `-File x.ps1 -Seeds a,b,c` hands a `[string[]]` parameter ONE string `a,b,c` (only `-Command` reads the comma as an array) - split it in the script: `$Seeds = @($Seeds | ForEach-Object { $_ -split ',' })`. A seed that rewords a phrase one of the case's OWN seeds looks for turns the case red with `seed changed nothing: [...] is not in the file` - red for another reason than the one probed; read the message, not the colour. The opposite trap: a `sed` or regex seed that matches NOTHING leaves the file unchanged, so the case PASSES and looks like it cannot fail (dev and qa reports of T37.2, T63.4, T63.5 and T63.7 each hit it) - prove the seed landed (sha256 or `git diff` differs from the backup) BEFORE reading the result, and prefer a PowerShell `.Replace()` that you check changed the text. Verified 2026-12-03 (retro, owner approved).
- **Verified:** 2026-12-02, Fable 5.2 (T62.2: 17 seeds of `global\agents\architect-agent.md` and 2 of `test-kit.ps1`, every restore equal to the backup)

### Seed a defect in a COPY of the kit and run the copy's own suite (the repository file is never written)
- **Command:** a `.ps1` driver written with the Write tool into the scratchpad. Per seed: make `%TEMP%\dadkit_seed_<8 hex>`, `Get-ChildItem -LiteralPath <kit> -File | Copy-Item -Destination <copy>`, `Copy-Item -LiteralPath <kit>\global -Destination <copy>\global -Recurse`, replace the text in the COPY's file (check first that it occurs exactly once), run `powershell -NoProfile -ExecutionPolicy Bypass -File <copy>\test-kit.ps1 -SkipBuild -Only "<regex>"`, print the PASS / FAIL lines, delete the copy in `finally`.
- **Does:** shows cases FAILING against a seeded defect of a script the kit itself depends on (`close-unit.ps1`, a dot-sourced library) without the repository copy ever holding the defect; `test-kit.ps1` takes `$kit` from its own folder, so every case - one that goes through `dad.cmd` included - runs the seeded copy. About 15 s per seed for five close-unit cases.
- **When:** the file to seed is a gate (a weakened `close-unit.ps1` must not sit in the working tree, not even for a minute), or several files are seeded together. For a static file the in-place recipe above is shorter.
- **Gotcha:** root files alone are not enough - `test-kit.ps1` reads `global\commands` while it LOADS and ends with `Cannot find path ...\global\commands` before the first case. Cases that need `docs\`, `templates\` or the built server are not served by this copy: keep `-Only` to cases that use root scripts. Hash the repository files before and after anyway; the two lists must be equal.
- **Verified:** 2026-12-02, Fable 5.2 (T63.1: 12 seeds of `close-unit.ps1`, `feel-lib.ps1` and `test-kit.ps1`, repository hashes equal before and after)

### Assert that a string holds NO invisible character (a BOM in an id, a CR in a reason): compare ORDINAL
- **Command:** `Assert ([string]::CompareOrdinal($got, 'T2.1|T2.2') -eq 0) "... [$got] ($($got.Length) chars)"` in a `Test-Case` of `test-kit.ps1`.
- **Does:** fails when `$got` differs from the expected text by a character a culture comparison ignores - a U+FEFF left in front of the first id of a file read without BOM detection, a zero-width character.
- **When:** the case pins what a file reader returns (ids, reasons, keys of a map) and the file may carry a BOM or CRLF.
- **Gotcha:** `-ceq` is case-sensitive but still compares by CULTURE: `([string][char]0xFEFF + 'T2.1') -ceq 'T2.1'` is True in PowerShell 5.1, and an `[ordered]@{}` map finds the key either way, so a seed that kept the BOM in the id passed the case until the comparison was ordinal. Print the length in the message - the stray character does not show in the console.
- **Verified:** 2026-12-02, Fable 5.2 (T63.1 qa: the seed `BOM kept in feel-exempt` passed with `-ceq` and fails with `CompareOrdinal`)

### Test a console-only script and its function seam from a suite case (input not a console; an EMPTY argument; `exit` in a dot-sourced script)
- **Command:** refusal: `$o = ('y' | & powershell -NoProfile -ExecutionPolicy Bypass -File <script.ps1> <args> 2>&1 | Out-String)`, then `$LASTEXITCODE`. Yes path: `& powershell -NoProfile -ExecutionPolicy Bypass -Command ". '<script.ps1>' <args>; <Invoke-TheOneFunction>"` in a CHILD process. An empty string as an argument: pass `'""'` (the two quote characters), not `""`.
- **Does:** the pipe makes `[Console]::IsInputRedirected` true in the child whatever the suite was started from, so the console refusal (exit 3) is the same at the owner's terminal and under an agent; the dot-source defines the script's functions without running its body, and the function's own `exit <code>` becomes the child's exit code.
- **When:** a case on `source-tier`, `change-apply` or `close-unit -FeelReviewed`, or any script that asks `[Console]::IsInputRedirected` before it writes.
- **Gotcha:** (1) WITHOUT the pipe a child started from a real terminal HAS a console - a case that leaves the pipe out passes under an agent and runs the yes path at the owner's desk. (2) PowerShell 5.1 DROPS a bare `""` on the way to a native command: `-FeelNote ""` arrives as `-FeelNote` with no value and PowerShell's own binder answers (`Missing an argument for parameter`, exit 1) - the script's check never ran. (3) `exit <n>` in a DOT-SOURCED script ends only that script: the `-Command` line goes on to its next statement. A body that runs on dot-sourcing and "refuses with exit 3" therefore does not stop the seam call that follows - guard the body with `if ($MyInvocation.InvocationName -eq '.') { return }` and assert in the case that the seam's output does not hold the refusal.
- **Verified:** 2026-12-02, Fable 5.2 (T63.2: `S63 AC3`, `S63 AC4`, `S63 AC13 (seam)`; the seed without the guard passed the seam case until its output was asserted)

### Run OpenCode once, headless, against a scratch config folder and an Ollama model (cmd.exe)
- **Command:** in ONE `cmd.exe` window: `set XDG_CONFIG_HOME=<scratch>\config`, then `cd /d <scratch>\project`, then `opencode models` (look for `ollama/<tag>`), then `opencode run --standalone --format json --auto -m ollama/<tag> "<prompt on one line>" > <capture>\run-output.json`.
- **Does:** `XDG_CONFIG_HOME` points OpenCode at `<scratch>\config\opencode` instead of the folder under the user profile; `--standalone` keeps the run off the shared background server, `--format json` prints JSON LINES (one object per line), `--auto` goes on with no person at the keyboard; `-m ollama/<tag>` picks a model Ollama serves (OpenCode finds them on its own).
- **When:** a measurement or a test of OpenCode that must not touch the real config folder (the S80 marker test, `docs/measurements/opencode-marker.md`). Starting OpenCode is the owner's act.
- **Gotcha:** (1) without `-m` the run used a cloud default model (`deepseek-v4.1-flash-free`, provider `opencode`). (2) OpenCode loads `opencode.json`, `.opencode\agents` and `.opencode\plugins` from the folder it is STARTED in: started elsewhere, the run output says `Unknown agent: <name>` and no plugin runs. (3) A new window has neither the variable nor the folder. (4) To read the prompt from a file use `set /p MKPROMPT=<file` and `"%MKPROMPT%"` - never the name `PROMPT`, which is cmd's own prompt string (repair: `prompt $P$G`). (5) No double quote inside the prompt. (6) One attempt ended in seconds with `provider.no-route` / `Model unavailable: ollama/<tag>`; cause not established, the next attempt ran after `opencode models` had listed the model. (7) Nothing is printed while it works (about four minutes for the marker test on `qwen3.8-27b-cc`).
- **Verified:** 2026-12-23, the owner at `cmd.exe` (OpenCode v2.6.7, `ollama/qwen3.8-27b-cc:latest`; record `docs/measurements/opencode-20261223.md`)

### The OpenCode marker test in one go: run-marker.cmd, then the record
- **Command:** `<kit>\harness-tests\opencode-marker\run-marker.cmd <scratch> <ollama tag> <marker> [-Force]` (after steps 1 to 3 of `docs/measurements/opencode-marker.md` prepared `<scratch>`). By hand, the last step is `powershell -NoProfile -ExecutionPolicy Bypass -File <kit>\harness-tests\opencode-marker\check-marker.ps1 -Log <capture>\marker-log.jsonl -RunOutput <capture>\run-output.json -Marker <marker> -OpenCodeVersion <version> -Model <tag> -Provider ollama [-ConfigDirRead <folder>] [-AgentDirRead <folder>] [-Force]`.
- **Does:** sets `XDG_CONFIG_HOME` and `OPENCODE_MARKER_LOG` for itself, changes into `<scratch>\project`, moves an earlier attempt's files to `<scratch>\capture\earlier\`, rebuilds the prompt with the marker, checks `opencode models`, runs, and starts `check-marker.ps1`, which prints `Verdict: ...` and writes `docs/measurements/opencode-<yyyymmdd>.md`.
- **When:** the owner repeats the marker test (a new OpenCode version, another model, Basalt once R67 has shipped). One script instead of seven typed steps: an interruption between typed steps cost two attempts on 2026-12-23.
- **Gotcha:** in a batch file `opencode` needs `call` (it is a `.cmd` shim; without `call` the batch ends with it). A record of the same day is refused without `-Force`. The checker refuses a log and a run output that share no session id (`are from different runs`, exit 2): a stale log once produced a `NOT ADMITTED` record that described neither run. Give a fresh marker on every run. The checker's own run is not OpenCode: re-running it on kept captures (to add `-ConfigDirRead`) is safe.
- **Verified:** 2026-12-23, the owner at `cmd.exe` (a scratch-folder form of this script, OpenCode v2.6.7, `ollama/qwen3.8-27b-cc:latest`, verdict `ADMITTED-WITH-LIMITS no working directory in the payload`); the tracked script was dry-run against a stub in place of OpenCode, Fable 5.2

### Point OpenCode at Basalt (a hand-declared OpenAI-compatible provider)
- **Command:** in the project's `opencode.json` add `"providers": { "basalt": { "name": "Basalt (local)", "package": "@opencode/ai/providers/openai-compatible", "settings": { "baseURL": "http://127.0.0.1:8080/v1" }, "models": { "qwen4": { "modelID": "qwen4", "capabilities": { "tools": true, "input": ["text"], "output": ["text"] }, "limit": { "context": 65536, "output": 8192 } } } } }`, then `opencode models` (look for `basalt/qwen4`) and run with `-m basalt/qwen4`.
- **Does:** makes the model Basalt serves on its OpenAI-compatible endpoint selectable in OpenCode; tool calls, a named sub-agent and the plugin hooks worked through it.
- **When:** OpenCode should use Basalt instead of Ollama (the marker test's Basalt run; R68 (c)).
- **Gotcha:** Basalt must already be running with the model loaded - check `curl -s http://127.0.0.1:8080/health` for `"loaded": true` (the owner starts Basalt, never the kit). `modelID` is the name Basalt serves (`qwen4`), the key before it is the name OpenCode shows. No key is needed while `/health` reads `api_key: false`. `check-marker.ps1 -Provider basalt` adds the limit `no Ollama route` to its verdict: its name for any provider other than Ollama. The `limit.output` value was given, not tuned.
- **Verified:** 2026-12-23, the owner at `cmd.exe` (OpenCode v2.6.7, Basalt v0.7.3, `basalt/qwen4`; record `docs/measurements/opencode-basalt-20261223.md`)

### Dry-run a .cmd that calls a real tool, with a STUB in its place (Git Bash): prove the stub is first on PATH
- **Command:** `export PATH="/c/path/to/stub:$PATH"; first=$(cmd //c "where opencode" | head -1 | tr -d '\r'); case "$first" in *stub*opencode.cmd) ;; *) echo "STUB NOT FIRST"; exit 1;; esac; USERPROFILE="$(cygpath -w /c/path/to/throwaway-home)" cmd //c "D:\kit\the-script.cmd" <args>`
- **Does:** runs the batch file end to end against a stub `opencode.cmd` (it only echoes its arguments), with a throwaway profile folder, and refuses to start when the stub is not the first `opencode` that `where` finds.
- **When:** before handing the owner a script that starts a tool an agent must not run itself (OpenCode, a model server), or one that writes under the user profile.
- **Gotcha:** write the PATH entry in the `/c/...` form. With `PATH="C:/path/to/stub:$PATH"` the colon after the drive letter is read as a list separator, the entry is lost, and the REAL tool runs (seen 2026-12-23: the real `opencode --version`, `--help` and `models` ran once that way; no model run). Check with `where` every time, not once.
- **Verified:** 2026-12-23, Claude Fable 5.2 (Git Bash on Windows 11; `harness-tests\opencode-probe\run-probe.cmd` against a stub)

### The OpenCode probe in one go: run-probe.cmd (round 2 - directory, turn end, tool names, user-level folders, commands)
- **Command:** `<kit>\harness-tests\opencode-probe\run-probe.cmd <scratch> <model> <marker> [-Pin <second model>] [-RealFolder] [-Force]`, e.g. `run-probe.cmd D:\scratch\oc-probe1 basalt/qwen4 MK-20261223-P1 -Pin ollama/qwen3-14b-cc:latest -RealFolder`
- **Does:** prepares `<scratch>` itself, makes one headless `opencode run` per phase (A, B, P, C, D1, C2, and E, E2 with `-RealFolder`), keeps every run's output and the plugin's log under `<scratch>\capture\`, and has `check-probe.ps1` write `docs\measurements\opencode-probe-<yyyymmdd>.md` (observations and `ANSWER` lines, no verdict).
- **When:** before a story wires the kit into OpenCode, or again on a new OpenCode version: it measures what the marker test does not (C15 (i)). Starting OpenCode is the owner's act; the suite reads the pinned capture under `harness-tests\opencode-probe\fixtures\` instead.
- **Gotcha:** (1) `-RealFolder` writes three probe files into `%USERPROFILE%\.config\opencode` and removes them at the end; after a broken run, `prepare-probe.ps1 -RealRemove` removes them (the plugin is inert without `OPENCODE_PROBE_LOG`). (2) `/name args` as the message of `opencode run` is NOT expanded into the command's template - it reaches the model as typed; a command runs through the plugin call `ctx.session.command`. (3) `executed: false` stands on successful tool events too; read a refusal from `session.tool.failed`. (4) The run used a `-Pin` model that `opencode models` listed, with its server up (Ollama, beside Basalt for the primary); a pin to a model that is not listed was not tried.
- **Verified:** 2026-12-23, the owner at `cmd.exe` (OpenCode v2.6.7, `basalt/qwen4`, pin `ollama/qwen3-14b-cc:latest`, about eight minutes; record `docs/measurements/opencode-probe-20261223.md`)

### Name local-tools in a project's opencode.json so the file can be tracked: the {env:DAD_HOME} form
- **Command:** in `opencode.json`: `"command": ["{env:DAD_HOME}\\local-tools\\bin\\Release\\net8.0\\local-tools.exe"]` (one element; `DAD_HOME` set where OpenCode is started). To measure the forms again: `<kit>\harness-tests\opencode-probe\run-mcp-probe.cmd <scratch> <model> <marker>`.
- **Does:** OpenCode puts the value of the environment variable in place of `{env:DAD_HOME}` and starts the server; the file holds no machine path.
- **When:** an `opencode.json` that is committed (what `new-project -OpenCode` and `upgrade-project -OpenCode` write).
- **Gotcha:** the form of `.mcp.json` (`${DAD_HOME}\...`) and `%DAD_HOME%\...` do NOT work under OpenCode, and OpenCode says nothing: exit code 0, an empty stderr, the `local-tools_` tools are just not offered. Check the tools, not the exit code.
- **Verified:** 2026-12-23, the owner at `cmd.exe` (OpenCode v2.6.7, `basalt/qwen4`; record `docs/measurements/opencode-mcp-forms-20261223.md`)

### Write to a child PowerShell's stdin from Windows PowerShell so that it also works in a UTF-8 console (no byte-order mark)
- **Command:** before `[System.Diagnostics.Process]::Start($psi)` with `RedirectStandardInput`: `try { if ([Console]::InputEncoding.CodePage -eq 65001 -and [Console]::InputEncoding.GetPreamble().Length -gt 0) { [Console]::InputEncoding = New-Object System.Text.UTF8Encoding($false) } } catch { }`; and in the reader, when the input is one JSON object: `$i = $raw.IndexOf('{'); if ($i -gt 0) { $raw = $raw.Substring($i) }`
- **Does:** keeps Windows PowerShell 5.1 from putting `EF BB BF` in front of the bytes a script writes to a child's stdin; the reader half makes a script accept a request that arrives with the mark anyway. The console's code page stays what it was.
- **When:** a script hands JSON to another script through `Process.Start` (the OpenCode shim to the guards), or reads JSON from a caller it does not control. To reproduce the fault: `cmd /c "chcp 65001 & powershell -File <script> & chcp 437"`.
- **Gotcha:** (1) the mark is written when the process STARTS, in front of everything, also when the bytes go to `StandardInput.BaseStream`. (2) The child decodes it by ITS console's code page (a child started with `CreateNoWindow` has a console of its own, 437 here), so it arrives as three other characters and `TrimStart([char]0xFEFF)` does not remove it. (3) A reader that fails OPEN turns this into silence: `dad-gates-smoke.ps1 -Harness opencode` said `1 intercepted, 2 silent` in a console left at 65001. (4) A pipe (`$json | & powershell -File x.ps1`) is not affected while `$OutputEncoding` is the default.
- **Verified:** 2026-12-23, Claude Fable 5.2 (Windows PowerShell 5.1 on Windows 11; cases `T82.10 S82 (byte-order mark, into the shim)` and `T82.10 S82 (UTF-8 console, shim to guard)`)

### A batch file that asks the person something: three traps (Ctrl+C at set /p, chcp and a redirected stdin, a substring of an undefined variable)
- **Command:** `set "GO=skip"` then `set /p GO=Type GO and press Enter to start (anything else skips this step): ` then `set "GO=%GO:"=%"` then `if /i not "%GO%"=="GO" goto :skipped`; and to read the console code page inside such a script: `for /f "tokens=*" %%c in ('chcp ^<NUL') do echo %%c`
- **Does:** starts a step only on an explicit word, and reads the code page without touching the script's own input.
- **When:** a `.cmd` the owner runs at a console that must also run unattended with its answers redirected from a file (a stub dry run).
- **Gotcha:** (1) Ctrl+C at a `set /p` prompt does NOT stop the batch file: it goes on with the variable as it was, so `Press Enter (Ctrl+C to stop)` stops nothing. (2) `chcp` swallows a redirected stdin: every answer after it is gone; give it `<NUL`. (3) `%X:~0,2%` with X UNDEFINED misparses the rest of an `if` line that holds a colon further on (`The syntax of the command is incorrect`, and the batch file ends): keep the variable defined before taking a substring.
- **Verified:** 2026-12-23, Claude Fable 5.2 (cmd.exe on Windows 11; `harness-tests\opencode-e2e\run-e2e.cmd` against a stub, both the GO path and the skipped path; trap (1) seen in the owner's run of the same day)

### The OpenCode end-to-end run in one go: run-e2e.cmd (install -OpenCode, a typed command, the gates, uninstall - all in a sandbox)
- **Command:** `<kit repo>\harness-tests\opencode-e2e\run-e2e.cmd <scratch> <model> <marker> [-Command "<name> <args>"] [-Force]`, e.g. `run-e2e.cmd D:\scratch\oc-e2e2 basalt/qwen4 MK-20261224-E2`; at its one prompt type `GO`, then in OpenCode pick the model, send `/tidy`, wait, quit, and answer three y/n/u questions.
- **Does:** exports the committed `HEAD` into `<scratch>\kit`, runs `install.ps1 -Cloud -OpenCode` and `new-project.ps1 -OpenCode` in a sandbox profile, then four headless `opencode run` phases (the local-tools entry, a generated agent, the loop guard, the Stop guard), `dad-gates-smoke.ps1 -Harness opencode`, one interactive step, the sandboxed `uninstall.ps1`, and `check-e2e.ps1`, which writes `docs\measurements\opencode-e2e-<yyyymmdd>.md`. The real profile folders, PATH, `DAD_HOME` and the installed kit are not written.
- **When:** after a change to the OpenCode generator, plugin, shim or install switch, or on a new OpenCode version: it is the only place the kit's OpenCode side runs under the real binary (the suite reads the pinned capture under `harness-tests\opencode-e2e\fixtures`). Starting OpenCode is the owner's act.
- **Gotcha:** (1) it runs the COMMITTED tree: commit first (the gate log is not counted). (2) `DAD_HOME` must name a kit that holds `local-tools\bin\Release\net8.0\local-tools.exe`, and the model server must be up. (3) The phases print nothing while they work. (4) Anything but `GO` at the prompt skips the interactive step; the record then reads `NOT-RUN` for it. (5) A second record of one day is named `-2` after the date. (6) Keep a copy of `<scratch>\capture` before anything else reads it.
- **Verified:** 2026-12-24, the owner at `cmd.exe` (OpenCode v2.6.7, `basalt/qwen4`, about five minutes with the interactive step; record `docs/measurements/opencode-e2e-20261224.md`)

## Verified by close-unit
<!-- Appended automatically when a unit closes clean. These ran and worked ON THIS MACHINE. -->
| Command | Does | When | Gotcha | Verified |
|---|---|---|---|---|
| `dotnet build local-tools\local-tools.csproj -c Release` | build this project | from the project root | verified by close-unit on T9.1 | 2026-09-29 |
| `powershell -NoProfile -ExecutionPolicy Bypass -File .\test-kit.ps1` | test this project | from the project root | verified by close-unit on T9.1 | 2026-09-29 |
