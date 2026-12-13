# Source: https://raw.githubusercontent.com/anomalyco/opencode/dev/CHANGELOG.md

<!-- Captured 2026-12-13 with ingest_url for Q9 of the 2026-12-12 topic (OpenCode's stability and
     licence): the release dates of the V2 releases it lists, and every "Breaking changes" and
     "Upgrade notes" section, plus the lines that speak about V1/V2 configuration compatibility or
     deprecation. Publisher: the anomalyco/opencode repository, branch dev. published = 2026-12-09,
     the date of the newest entry (v2.5.1) as printed in the file.

     THIS FILE IS AN EXCERPT. The full file is about 2,500 lines and begins "Release notes for
     OpenCode V2, newest first"; its oldest entry is v2.0.26 (2026-10-08) - it holds nothing older.
     Kept: the intro line, the version/date of every entry, and verbatim the Breaking changes and
     Upgrade notes sections (some long ones abridged, marked "[...]") and the named configuration
     lines. Omitted: Highlights, Core/TUI/Desktop/SDK/Extensions improvement and bug-fix lists.
     Pull-request links reduced to their numbers; "Thanks @user" credits removed. Non-ASCII
     (em-dashes, arrows, quotes) replaced with ASCII. Dates are as printed (they can differ by a
     day from the npm publish times in S064, which are UTC). -->

# Changelog

Release notes for OpenCode V2, newest first.

## Entries in the file (version - date as printed)

v2.5.1 - 2026-12-09
v2.5.0 - 2026-12-09
v2.4.6 - 2026-12-08
v2.4.5 - 2026-12-04
v2.4.4 - 2026-12-02
v2.4.3 - 2026-11-29
v2.4.2 - 2026-11-25
v2.4.1 - 2026-11-23
v2.4.0 - 2026-11-23
v2.3.2 - 2026-11-18
v2.3.1 - 2026-11-17
v2.3.0 - 2026-11-13
v2.2.7 - 2026-11-10
v2.2.6 - 2026-11-06
v2.2.5 - 2026-10-30
v2.2.4 - 2026-10-30
v2.2.3 - 2026-10-30
v2.2.2 - 2026-10-29
v2.2.1 - 2026-10-29
v2.2.0 - 2026-10-27
v2.1.4 - 2026-10-23
v2.1.3 - 2026-10-22
v2.1.2 - 2026-10-21
v2.1.0 - 2026-10-20
v2.0.32 - 2026-10-16
v2.0.30 - 2026-10-15
v2.0.29 - 2026-10-14
v2.0.28 - 2026-10-13
v2.0.27 - 2026-10-12
v2.0.26 - 2026-10-08

(No entry for v2.1.1 or v2.0.31, which the npm registry lists - S064.)

## v2.5.0 - 2026-12-09

### Upgrade notes

- **`plugin.use` policy is stricter.** It now checks what npm actually installs, so a Git or URL plugin needs an allow rule for its exact source (`github:acme/plugin`, `git+https://...`): wildcards such as `allow acme-*` no longer match Git or URL sources, and under `deny *` they're blocked. Aliases are checked as the real package (`x@npm:pkg` as `pkg`), and a spec npm can't parse is blocked whenever any `plugin.use` deny exists. (#69172)

## v2.4.2 - 2026-11-25

### Upgrade notes

- **"Always allow" for a web fetch allows that site only.** It used to allow every URL. Approvals saved by earlier versions stay as they were. (#66000)
- **Automations keep running after a failed run.** [...] (#66422, #65626)
- **Sending to an archived session unarchives it.** [...] (#66348)
- **Plan mode's rules are in the system prompt.** Sessions already in Plan mode get the rules once more after upgrading. (#63669)

## v2.4.0 - 2026-11-23

### Upgrade notes

- **Image tool renamed.** `experimental_image_generate` is now `generate_image`. Permission rules with the old name are mapped automatically, but saved "always allow" approvals are not, so it asks again once. (#65682)
- **Plugins that follow a version now update on their own.** A plugin written as `name@latest`, a version range (such as `name@^1.2.0`), a Git branch or a Git `semver:` range is checked on startup and every 24 hours, and a newer match is installed and reloaded. Ranges never leave their range, and if a new version fails to load the previous one keeps running. A bare `name`, an exact version, another tag such as `@next`, a Git tag or a commit hash doesn't update itself; `opencode plugin update` still updates those by hand. (#64764, #65052, #65056)
- **GitHub Copilot no longer reads `GITHUB_TOKEN`.** Set `COPILOT_GITHUB_TOKEN` or sign in with OAuth. (#64697)
- **MCP servers are tried on the newest protocol first.** A server without a `protocol` setting is probed before falling back to the legacy handshake. Set `protocol: "legacy"` on a server that misbehaves. (#65282)
- **The TUI `opencode` theme changed.** [...] (#64988)
- **Chat links open in the browser pane.** [...] A `browser` deny in your permission rules refuses every agent browser call. (#63002)
- **OpenCode Go connects through OpenCode.** [...] (#65466)
- **New desktop shortcut.** [...] (#65428, #64394)
- **Code Mode session tool paths moved.** `tools.opencode.session_rename` and `session_move` are now `tools.opencode.session.rename` and `.move`. Direct tool names and permission actions are unchanged. (#65080)
- **TUI plugins need OpenTUI 0.9.4.** `@opencode/plugin` requires `@opentui/core` and `@opentui/solid` 0.9.4 or later. [...] (#63989)
- **SDK: plugins load in the background again.** [...] In v2.2.7 the model, provider, `generate.*`, `voice.*` and `websearch.query` endpoints started waiting up to 5 seconds for plugins and returning 503 after that (#63040); this release removes that wait. [...] (#63814)
- **Desktop voice needs a matching server.** [...] (#65506)
- **Storage write path.** Assistant parts are now saved as their own rows. `experimental.part_rows: false` restores the old path for this release. (#65039)

## v2.2.7 - 2026-11-10

### Breaking changes

#### `@opencode/ai`: `ImageResponse.image` is removed

This affects code that imports `@opencode/ai` directly. Read `response.images[0]` instead of `response.image`. (#63011)

#### SDK: fewer endpoints wait for plugins to load

[...] (#62796, #63040)

## v2.2.3 - 2026-10-30

### Breaking changes

#### TUI plugins require OpenTUI 0.8

`@opencode/plugin` now requires `@opentui/core` and `@opentui/solid` 0.8.0 or later. [...] (#60385)

#### Managed policy: `integration.use` covers integrations only

`integration.use` now controls which integration accounts can be used, and the new `mcp.use`, `skill.use`, and `plugin.use` actions control MCP servers, skills, and plugins. Rules with the old `mcp:`, `skill:`, and `plugin:` resource prefixes are converted automatically, but a bare `integration.use` rule no longer applies to MCP servers, skills, or plugins. (#60315)

## v2.2.1 - 2026-10-29

### Breaking changes

#### `@opencode/ai` provider removals and renames

These changes affect code that imports `@opencode/ai` directly. They don't change the CLI, Desktop, or the HTTP API. [...] (#59977, #59506, #59765)

### SDK - Improvements (one line kept)

- Group experimental generated-client methods under `client.experimental`; previous locations remain as deprecated aliases until the next minor release. (#59072)

## v2.2.0 - 2026-10-27

### Breaking changes

#### `@opencode/ai` root is now the Promise API

`@opencode/ai` now works like `@opencode/sdk` and `@opencode/client`: the package root exports the Promise API, and the Effect API moved to `@opencode/ai/effect`. `@opencode/ai/promise` is removed, and the wildcard subpath export is replaced with an explicit list of provider and protocol entry points. (#58847, #59183)

#### The OpenCode GitHub Action is removed

The OpenCode GitHub Action is no longer published. Remove it from your workflows. (#59032)

#### TUI plugins require OpenTUI 0.7

`@opencode/plugin` now requires `@opentui/core` and `@opentui/solid` 0.7.0, up from 0.6.8 or later. Plugins that depend on OpenTUI 0.6 fail to install until they upgrade. [...] (#59295)

## v2.1.0 - 2026-10-20

### Breaking changes

Version 2.1 makes intentional changes to public SDK, HTTP message/event, and plugin contracts so provider replay data and compaction use consistent names and shapes. Integrations must adopt the new fields. Existing stored sessions, credentials, and older session imports remain readable through compatibility decoders; no database migration is required. (#57260)

[Sub-sections "Provider replay data is now `native`", "Tool call and result data share `tool.native`", "Key credential setup answers move to `metadata`", "Summary compactions reference kept messages" omitted. One sentence kept:] Existing stored credentials and `opencode auth import` still accept the old shape. [...] This compatibility is for storage/import, not a reason to keep sending `configuration` in public writes.

## Configuration-compatibility lines from other entries

v2.2.7 (Core, bug fixes):
- A v1 model override that sets only some capabilities no longer resets the others, so catalog capabilities like PDF input are kept. (#62573)
- A v1 provider config that sets both `api` and `options.baseURL` keeps `options.baseURL`. (#62570)

v2.0.30 - 2026-10-15 (Core, improvements):
- Publish a configuration schema that accepts both V1 and V2 configuration shapes during migration. (#55524)

v2.0.29 - 2026-10-14 (Core, improvements):
- Stabilize access policies under the top-level `policies` configuration key while retaining compatibility with `experimental.policies`. (#55297)
- Allow migrated V1 npm provider configuration to target built-in provider routes. (#55254)

v2.0.28 - 2026-10-13:
- Preserved unknown V1 OpenAI-compatible model options in migrated request bodies. (#54694)

v2.4.0 - 2026-11-23:
- A plugin tool can set `options.codemode` to an object [...]. Top-level `options.pinned` still works but is deprecated. (#64515)

No entry in the file names a removal date or a removal version for V1 configuration keys.
