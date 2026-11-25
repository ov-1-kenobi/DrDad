# Archived tasks - story S52
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T52.1 - text a user reads says DrDad: banners, the Stop-hook message, headers, the two GUIDE lines   (Story S52)
- **Goal:** story S52 AC2 and the kind (a) strings.
- **Touches:** `dad.cmd`, `dad-guard.ps1`, `install.ps1`, `uninstall.ps1`, `uninstall.cmd`, `publish-run.ps1`, `dad-doctor.ps1`, `new-project.ps1`, `new-project.cmd`, `voice.cmd`, `voice.py`, `global/commands/scaffold.md`, `docs/GUIDE.md`, `test-kit.ps1`
- **Do:**
  1. Read the case `the old brand is gone, and pre-rename projects still work` in `test-kit.ps1` first - it is the pattern. List the kind (a) hits: `git grep -n "DAD-kit"` minus the placeholder path, minus the git identity, minus the two markers, minus history.
  2. Cases FIRST (`S52 AC2: ...`): the output of `dad.cmd` with no arguments, the Stop-hook block message (the existing stop-guard cases show how to provoke a block on a fixture), and the banners of a sandboxed install and uninstall contain `DrDad` and not `DAD-kit`. Show them FAILING.
  3. Change each string. In `dad.cmd` also look at why its usage text prints "The system cannot find the file specified." in the middle (seen 2026-11-24, between the `reindex` and `scan-secrets` lines - probably an unescaped `<` or `>` in an `echo`); fix it and add an assertion that the usage output contains no such line.
  4. Do not touch the placeholder path, the git identity or the markers in this task (T52.2, T52.3, T52.4).
- **Acceptance:** the cases pass and failed before; `-Only "S52|old brand|stop guard|dad.cmd usage|S29|S33"` passes.
- **Depends on:** T51.2
- **Context:** Story S52; the review of 2026-11-24 counted 291 Stop-hook blocks in one project that began "DAD-kit stop guard:". The command stays `dad`; script names, `DAD_HOME` and `.dad-*` files are not renamed. `.cmd` files are CRLF, everything else LF; ASCII only.
- **Refs:** DESIGN R8 (installer), R22 (the Stop hook); Story S5; the suite case `the old brand is gone, and pre-rename projects still work` (the decided pattern: assert the old name is absent, and that what was set up under it still works).

### [x] T52.2 - the kit commits as `DrDad <drdad@local>`, and its two commit subjects start `DrDad`   (Story S52)
- **Goal:** story S52 AC3.
- **Touches:** `close-unit.ps1`, `new-project.ps1`, `upgrade-project.ps1`, `publish-run.ps1`, `test-kit.ps1`
- **Do:**
  1. Find every dependence on the old identity or subjects first: Grep the kit's scripts and the suite for `DAD-kit`, `dad-kit@local`, `DAD scaffold`, `DAD upgrade`, `--author`, `%an`, `%ae`. Report what you find. Where a script recognises a kit commit by author or subject, make it accept both the old and the new form (existing projects have old commits in their history).
  2. Case FIRST (`S52 AC3: ...`): on a fixture, a `close-unit` task close, a scaffold (`new-project.ps1` into a sandbox) and an upgrade baseline are authored `DrDad <drdad@local>`, and the scaffold and baseline subjects start `DrDad scaffold:` / `DrDad upgrade:`. Show it FAILING.
  3. Change the five identity sites and the two subjects.
- **Acceptance:** the case passes and failed before; `-Only "S52|close-unit|new-project|upgrade-project|publish|0\.60\.0|0\.61\.0"` passes.
- **Depends on:** T52.1
- **Context:** Story S52. `close-unit.ps1` commits with `git -c user.name=... -c user.email=...` so a close works on a machine with no git identity configured. `doc-stats` finds a unit's commit by the unit id in the subject, not by author (confirm it).
- **Refs:** DESIGN R13 (the scaffold commit and its `-c` identity fall-back), R15 (upgrade baseline); Story S39 (close-unit commits); the suite case `the old brand is gone, and pre-rename projects still work`.

### [x] T52.3 - markers: the `~/.bashrc` block and the hook header carry the new name, and the old ones are recognised and replaced   (Story S52)
- **Goal:** story S52 AC4.
- **Touches:** `install.ps1`, `uninstall.ps1`, `install-hooks.ps1`, `upgrade-project.ps1` (if it detects the hook by header), `test-kit.ps1`
- **Do:**
  1. Read the existing cases on the bashrc block (Grep `# >>> DAD-kit >>>` in `test-kit.ps1` - install writes one managed block, a re-install does not stack a second, uninstall strips it) and on the hook (Grep `dad-hook-version` and `0.61.0 hook:`): they define the behaviour to keep.
  2. Cases FIRST (`S52 AC4: ...`), all sandboxed: (i) a profile whose `.bashrc` already holds an OLD-name block: after install there is exactly one block, with `# >>> DrDad >>>` markers and the current content; (ii) uninstall removes a block of either name and leaves the rest of the file byte-identical; (iii) a project whose pre-commit hook has the header `# DAD-kit pre-commit (dad-hook-version: 2)` (and one with the v1 header the suite already builds): `install-hooks.ps1` upgrades it in place, the new header says DrDad, and a commit still runs the scanner and the status guard; (iv) a hook that is NOT the kit's is still left alone. Show them FAILING.
  3. Implement: one shared pattern that matches either name for the block and for the header, each with a comment saying the old name is matched on purpose (S52 AC1 will allow exactly these lines).
- **Acceptance:** the cases pass and failed before; `-Only "S52|bashrc|hook|install|uninstall|0\.60\.0 #1|0\.61\.0 hook"` passes.
- **Depends on:** T52.2
- **Context:** Story S52. Real machine state is off limits (R35): every case uses a sandbox profile and a sandbox project. `uninstall.ps1`'s bashrc cleanup is scoped by its sandbox parameters since S1 - read how before writing the case.
- **Refs:** DESIGN R8, R20 (the pre-commit hook), R35 (sandboxed verification); Stories S1 (uninstall scoping) and S38 (hook v2); the suite cases on the managed `~/.bashrc` block and `0.61.0 hook:`.

### [x] T52.4 - [e2e] the dev-path placeholder becomes `C:\Projects\Claude\MCP\DrDad`, the installer rewrites both names, and nothing outside history says DAD-kit   (Story S52)
- **Goal:** story S52 AC5 and AC1 - the final sweep.
- **Touches:** `settings.json`, `.mcp.json`, `copilot-hooks.json`, `templates/_common/.mcp.json`, `templates/unity/.mcp.json`, `install.ps1`, `package-kit.ps1`, `README.md`, `docs/PUBLISHING.md`, `docs/GUIDE.md`, `test-kit.ps1`. The kit's own `CLAUDE.md` names the placeholder in its Conventions section: report the exact line to change and do NOT edit that file - the orchestrator applies it.
- **Do:**
  1. Read how `install.ps1` rewrites the placeholder (Grep `DAD-kit` and `Replace($old` in it: it works on the PARSED JSON object, on the hook commands and on `.mcp.json`) and how `package-kit.ps1` checks that the packaged files still carry it. JSON is edited by parse and serialize or by exact small text edits, never by a blind replace across a file (backslashes are escaped in JSON: the placeholder appears as `C:\\Projects\\Claude\\MCP\\DAD-kit` there).
  2. Cases FIRST: `S52 AC5: ...` - a sandboxed install from a kit copy whose config files carry the NEW placeholder, and one from a copy that still carries the OLD one, both end with the real location in the installed settings and no placeholder of either name; the package built by `package-kit.ps1` carries the new placeholder. `S52 AC1: ...` - no tracked file outside history (CHANGELOG, `docs\STORIES.md`, `docs\TASKS.md`, `docs\archive`, `grades`, `docs\DESIGN.md` until the unlock) contains `DAD-kit` or `dad-kit@local` except the lines T52.3 marked and this case's own; the case lists the allowed lines by file and marker comment. Show them FAILING.
  3. Change the placeholder in every file that carries it, the constant `install.ps1` looks for (it must look for both), and `package-kit.ps1`'s check. The repo-root `.mcp.json` keeps its deliberate exception (its `command` points at the installed copy; only `LOCALTOOLS_DOCS_DIR` carries the placeholder - CLAUDE.md, Conventions).
  4. README (the passage "You will still see `DAD-kit` inside ...") and `docs/PUBLISHING.md` (the same sentence): say what is true now. GUIDE: any remaining mention.
  5. Run the whole S52 set and the installer and package cases.
- **Acceptance:** both cases pass and failed before; `-Only "S52|placeholder|package-kit|install|S29|S33|old brand|mcp"` passes; the report lists the CLAUDE.md line for the orchestrator.
- **Depends on:** T52.3
- **Context:** Story S52. The placeholder exists so that committed config files carry no real machine path; `install.ps1` rewrites it to the real install location (CLAUDE.md, Conventions). Generated projects do not carry it (since 0.60.0 their `.mcp.json` uses `${DAD_HOME}`), so no project migration is needed - confirm that by reading `new-project.ps1`.

