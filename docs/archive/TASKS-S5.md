# Archived tasks - story S5
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T5.1 - Rename packaged output DAD-kit -> DrDad (package-kit.ps1 + its test assertion + README note)   (Story S5)
- **Goal:** `package-kit.ps1` produces `DrDad-v<version>` (folder or zip) instead of `DAD-kit-v<version>`,
  with the validation gate and README updated to match, while leaving the dev-path placeholder, `.bashrc`
  markers, and every template `.mcp.json` placeholder string exactly as `DAD-kit` (unchanged, by design).
- **Touches:** `package-kit.ps1`, `test-kit.ps1` (packaging assertion near line 614), `README.md`
- **Do:**
  1. In `package-kit.ps1`, change `$name = "DAD-kit-v$version"` to `$name = "DrDad-v$version"`, and update
     the two header-comment examples near the top of the file that show the old `DAD-kit-v...` name to show
     `DrDad-v...` instead.
  2. In `test-kit.ps1`, update the packaging assertion currently reading
     `$out = Join-Path $sb "DAD-kit-v$v"` (around line 614) to `$out = Join-Path $sb "DrDad-v$v"` so the
     gate matches the renamed output.
  3. In `README.md`, update the naming note that currently says the zip "is named `DAD-kit-v<x>.zip` for
     historical reasons" to reflect the new packaged name (`DrDad-v<x>.zip`), while keeping the explanation
     that `DAD-kit` persists internally as the dev-path placeholder (`install.ps1`'s
     `C:\Projects\Claude\MCP\DAD-kit`).
  4. Do NOT touch `install.ps1`'s `$old` placeholder, the `.bashrc` managed-block markers
     (`# >>> DAD-kit >>>` / `# <<< DAD-kit <<<`), or any `templates\*\.mcp.json` placeholder string - all
     of those must still say `DAD-kit` after this change (per S5's Context: this is a full-rename scope
     that was explicitly deferred).
- **Acceptance:** `package-kit.ps1 -Folder` produces a `DrDad-v<version>` folder (not `DAD-kit-v<version>`)
  and `package-kit.ps1` (zip mode) produces `DrDad-v<version>.zip`; the dev-path placeholder inside the
  packaged output's `.mcp.json` etc. is untouched and still reads `DAD-kit`; `test-kit.ps1`'s packaging
  assertion expects `DrDad-v$v` and the full validation gate still passes (`0 failed`); `README.md`'s
  naming note reflects `DrDad-v<x>` while still explaining why `DAD-kit` persists internally (S5 AC1-AC4).
- **Depends on:** none
- **Refs:** S5 (pins the exact old/new strings for every file this task touches; no external research needed)
- **Context:** Per Story S5 (R8, cosmetic-only): "DAD-kit" is not just a display name - `install.ps1`'s
  dev-path placeholder, the `.bashrc` managed-block markers, and ~15 `test-kit.ps1` assertions all depend
  on that literal string, so this story is scoped to ONLY the packaged output's name. A full rename
  (placeholder + bashrc markers + every template `.mcp.json` + migration for existing installs) was
  considered and deliberately deferred - out of scope here; do not let this task drift into that scope.

