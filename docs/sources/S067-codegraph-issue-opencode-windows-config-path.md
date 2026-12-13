# Source: https://github.com/colbymchenry/codegraph/issues/535

<!-- Captured 2026-12-13 with ingest_url for Q9 of the 2026-12-12 topic (the point Q6 left open: what
     `~/.config/opencode` is on Windows). SECONDARY, THIRD-PARTY source: an issue in another project
     (CodeGraph, an MCP server that writes OpenCode's config), not OpenCode's own documentation. It is
     captured because no OpenCode page found states the Windows path. Its statements concern OpenCode
     V1 (the run cited is opencode 1.17.4); S065 says V2 reads the same configuration locations as V1.
     published = 2026-06-12, the date of the last activity shown (the maintainer's closing comment);
     the issue was opened 2026-05-28.

     THIS FILE IS AN EXCERPT. Kept: the title, the issue body (bug, reproduction, expected behaviour,
     environment, workaround) and the project maintainer's closing comment. Omitted: two unrelated
     comments, the page chrome. All user names removed and replaced with a role ([reporter],
     [maintainer]); cross-references to other repositories kept as written. Non-ASCII (arrows, check
     marks, bullets) replaced with ASCII. -->

opencode config path on Windows uses %APPDATA% instead of ~/.config/opencode/ #535  (Closed)

[reporter] opened on May 28, 2026

Describe the bug
On Windows, CodeGraph's opencode installer target writes config to %APPDATA%\opencode\ instead of ~/.config/opencode\. However, opencode uses ~/.config/opencode/ on all platforms including Windows, so the MCP config is never picked up.
This is a known issue affecting multiple projects - see:
- Documentation mismatch: Config path on Windows uses %APPDATA% instead of ~/.config NoeFabris/opencode-antigravity-auth#265
- docs: Windows config path is incorrect - plugin uses %APPDATA%, not ~/.config NoeFabris/opencode-antigravity-auth#251
- [Bug]: incorrect path for opencode on windows vercel-labs/skills#208

To Reproduce
1. Install CodeGraph globally on Windows
2. Run codegraph init -i in a project
3. Select opencode as a target
4. Config is written to %APPDATA%\opencode\ (wrong location)
5. OpenCode does not detect CodeGraph MCP server

Expected behavior
Config should be written to ~/.config/opencode/opencode.jsonc on all platforms including Windows.

Environment
- OS: Windows
- CodeGraph version: latest
- OpenCode config path: C:\Users\<user>\.config\opencode\opencode.jsonc

Workaround
Manually create/edit ~/.config/opencode/opencode.jsonc:
{
  "mcp": {
    "codegraph": {
      "type": "local",
      "command": ["<path-to-codegraph-binary>", "serve", "--mcp"],
      "enabled": true
    }
  }
}

[two comments omitted]

[maintainer] closed this as completed in #836 on Jun 12, 2026, commenting:

Fixed in #836, on main for the next release. You were exactly right about the root cause - confirmed against opencode's source: it resolves config with xdg-basedir (XDG_CONFIG_HOME ?? ~/.config) on every platform, and never reads %APPDATA%.
What landed:
- The installer now writes the global entry to ~/.config/opencode/opencode.jsonc on all platforms, honoring XDG_CONFIG_HOME - including the case where ~/.config/opencode doesn't exist yet (installing codegraph before opencode's first run works).
- codegraph install and codegraph uninstall both sweep a stale codegraph entry out of the old %APPDATA%\opencode location, so anyone bitten by this self-heals by re-running codegraph install after upgrading. Other servers and comments in that file are left untouched.

Validated end-to-end on a real Windows 11 machine: install with a stale %APPDATA% entry seeded -> entry written to C:\Users\<user>\.config\opencode\opencode.jsonc, stale entry removed -> real opencode 1.17.4 opencode mcp list reports:
  [ok] codegraph connected
       codegraph serve --mcp

Until the release ships, your manual workaround in the issue body is correct. [...]
