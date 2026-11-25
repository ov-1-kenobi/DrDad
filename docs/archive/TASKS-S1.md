# Archived tasks - story S1
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T1.1 - uninstall.ps1 default behavior (remove kit commands/agents, restore settings.json)   (Story S1)
- **Goal:** `uninstall.ps1` with no switches removes exactly the kit's own installed files and restores the
  prior `settings.json`, reversing what `install.ps1` put down, without touching anything else.
- **Touches:** `uninstall.ps1`
- **Do:** Implement `param([switch]$Full)`. Reuse install.ps1's `Have` helper pattern. Remove ONLY the 6
  kit command files (`scaffold.md, design.md, taskmap.md, proto.md, spec.md, build.md` - and the wider set
  install.ps1 actually ships: `assets, tidy, stories, diagram, audit, grade` per DESIGN R6/R7) from
  `%USERPROFILE%\.claude\commands\` and the kit's agent files from
  `%USERPROFILE%\.claude\agents\` by exact name, matching install.ps1's file lists (do not delete the
  folders or any other file in them). Restore `%USERPROFILE%\.claude\settings.json` from
  `settings.json.bak` if that backup exists; otherwise warn and leave `settings.json` untouched. Print a
  dry-run list of what would be removed before removing it.
- **Acceptance:** After running `uninstall.ps1` (no switches), the kit's command + agent files named above
  are gone from `~/.claude/commands` and `~/.claude/agents`, and `settings.json` matches the restored
  `.bak` (AC1 from Story S1).
- **Depends on:** none
- **Context:** install.ps1 copies `global\commands\*.md` -> `%USERPROFILE%\.claude\commands\` and
  `global\agents\*.md` -> `%USERPROFILE%\.claude\agents\`, and writes `%USERPROFILE%\.claude\settings.json`
  after backing up any prior copy to `settings.json.bak`. Keep the command/agent name lists here in sync
  with install.ps1's lists - that sync is the whole point of this task.

### [x] T1.2 - uninstall.ps1 -Full (remove model variants + tuning env vars)   (Story S1)
- **Goal:** `uninstall.ps1 -Full` additionally tears down the Ollama model variants and the tuning
  environment variables install.ps1 set, on top of the default T1.1 behavior.
- **Touches:** `uninstall.ps1`
- **Do:** When `-Full` is passed, `ollama rm` the 4 `-cc` variants (`devstral-cc`, `gemma4-cc`,
  `qwen3-14b-cc`, `qwen3-coder-next-cc`) and remove the 3 `OLLAMA_*` User environment variables
  (`OLLAMA_FLASH_ATTENTION`, `OLLAMA_KV_CACHE_TYPE`, `OLLAMA_KEEP_ALIVE`) that `ollama-tuning.ps1` sets.
  Never touch the kit folder itself, the npm `@anthropic-ai/claude-code` package, or the VS Code
  extension - print that those three are manual steps for the user.
- **Acceptance:** After `uninstall.ps1 -Full`, `ollama list` no longer shows the 4 `-cc` variants and the 3
  `OLLAMA_*` User env vars are gone, while the kit folder/npm package/VS Code extension are left in place
  and reported as manual (AC2 + AC4 from Story S1).
- **Depends on:** T1.1
- **Context:** install.ps1 builds `devstral-cc`, `gemma4-cc`, `qwen3-14b-cc`, `qwen3-coder-next-cc` via
  Ollama and sets `OLLAMA_FLASH_ATTENTION`, `OLLAMA_KV_CACHE_TYPE`, `OLLAMA_KEEP_ALIVE` as User env vars
  (see `ollama-tuning.ps1`). `-Full` is opt-in specifically because these are heavier/slower to rebuild
  than the file copies T1.1 reverses.

### [x] T1.3 - uninstall.cmd launcher   (Story S1)
- **Goal:** A double-clickable launcher for `uninstall.ps1`, mirroring `install.cmd`'s shape.
- **Touches:** `uninstall.cmd`
- **Do:** Create `uninstall.cmd` containing
  `powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0uninstall.ps1" %*` followed by `pause`, ASCII
  only, exactly mirroring how `install.cmd` launches `install.ps1`.
- **Acceptance:** Running `uninstall.cmd` (with or without `-Full` passed through `%*`) invokes
  `uninstall.ps1` with the same arguments and pauses for the user to read the output.
- **Depends on:** T1.1
- **Context:** `install.cmd` is the pattern to mirror - same `powershell -NoProfile -ExecutionPolicy Bypass
  -File "%~dp0<script>.ps1" %*` + `pause` shape, per CLAUDE.md's "Global commands/agents" convention of
  keeping installer/uninstaller symmetric.

### [x] T1.4 - Document uninstall + add to validation gate   (Story S1)
- **Goal:** `uninstall.ps1`/`.cmd` are parseable, ASCII-only, and documented/gated like every other kit
  script.
- **Touches:** `uninstall.ps1`, `uninstall.cmd`, README files table, `docs/DESIGN.md`, `test-kit.ps1`
- **Do:** Confirm `uninstall.ps1` parses via the PowerShell AST parser and that both `uninstall.ps1` and
  `uninstall.cmd` are ASCII-only (no em-dashes, arrows, or smart quotes - use `-`, `->`, straight quotes).
  Add `uninstall.ps1`/`uninstall.cmd` to the README's files table and to `docs/DESIGN.md`. Add a
  `Test-Case` to `test-kit.ps1`'s validation gate asserting `uninstall.ps1` parses + both files are ASCII.
- **Acceptance:** `test-kit.ps1` includes a case that parses `uninstall.ps1` (PS AST) and asserts
  `uninstall.ps1`/`uninstall.cmd` are ASCII-only, and it passes (AC3 from Story S1).
- **Depends on:** T1.1, T1.2, T1.3
- **Context:** Per CLAUDE.md's validation gate: "Add a `Test-Case` for any bug you fix here - that is how
  this gate stays useful," and R19 (`test-kit.ps1` is THE validation gate, ASCII/parse checks included).

