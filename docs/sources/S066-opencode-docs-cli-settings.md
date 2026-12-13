# Source: https://opencode.ai/docs/cli/config/

<!-- Captured 2026-12-13 with ingest_url for Q9 of the 2026-12-12 topic (and the point Q6 left open):
     the one OpenCode documentation page found that states how XDG_CONFIG_HOME changes the
     configuration folder (`$XDG_CONFIG_HOME/opencode/...` instead of `~/.config/opencode/...`), and
     how the V1 tui.json is handled under V2. Publisher: OpenCode documentation site (opencode.ai).
     Page carries no date: published = undated.

     THIS FILE IS AN EXCERPT. Kept: the intro, "Configuration file" and "Legacy tui.json" sections.
     Omitted: Inline config and every settings table (Appearance ... Debug and experimental). The
     page states the XDG rule for cli.json only; it says nothing about Windows. Transcription notes:
     navigation text and Copy-button labels dropped; non-ASCII replaced with ASCII. -->

Settings

CLI settings control the terminal clients only. They are separate from the server and project settings in
opencode.json(c).
Press Ctrl+P, then select Open settings to change common settings from the TUI.

## Configuration file
OpenCode stores CLI settings in one global file:

~/.config/opencode/cli.json

When $XDG_CONFIG_HOME is set, OpenCode uses:

$XDG_CONFIG_HOME/opencode/cli.json

There is no project-local CLI settings file. Add the published JSON Schema for validation and autocomplete:

cli.json
{
  "$schema": "https://opencode.ai/v2/cli.json"
}

OpenCode adds $schema when it creates or migrates this file. Valid edits reload while the TUI is running.
Unknown settings are ignored. Keep $schema so your editor flags invalid values.

## Legacy tui.json
V1 kept terminal client settings in tui.json. V2 reads it once, as a migration source, and never layers it under
cli.json:
- When cli.json is missing, the CLI creates it from the supported settings in the global tui.json next to it and
  from the saved preferences in kv.json in the state directory.
- Once cli.json exists, tui.json is ignored. Later edits to it have no effect, and you can keep or delete it.
- Deleting cli.json runs the migration again on the next start.
- The legacy files are never changed or deleted.
- Only the global tui.json is read. Project-local tui.json files and tui.jsonc are not migrated.

[Inline config and the settings reference: omitted]
