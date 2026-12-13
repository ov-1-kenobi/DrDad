# Source: https://opencode.ai/docs/build/plugins/
<!-- Captured 2026-12-13 with ingest_url for Q8 of the 2026-12-12 topic (OpenCode's hooks): what a plugin
     package is (TypeScript/JavaScript ES module depending on @opencode/plugin), its server/TUI/GUI/RPC
     parts, and how it is loaded. Publisher: OpenCode documentation site (opencode.ai), "Build > Plugins >
     Overview". Page carries no date: published = undated.
     Full page. Transcription notes: navigation text, Copy-button labels and the closing link cards dropped;
     code blocks marked with ```; non-ASCII replaced with ASCII (curly apostrophes -> '). -->

Building plugins

Plugins modify OpenCode's behavior and add new features. A plugin is one package with a server part, a TUI part, a GUI
part, or any combination.

.opencode/plugins/example/index.ts
```
import { Plugin } from "@opencode/plugin"

export default Plugin.define({
  id: "example",
  async setup(ctx) {
    await ctx.storage.set("loaded", true)
  },
})
```
Migrating an existing OpenCode 1 plugin? Follow the V1 plugin migration guide.

## Parts
Each part is an export of the package. Every part's SDK comes from the one @opencode/plugin dependency.

package.json
```
{
  "name": "opencode-acme-plugin",
  "version": "1.0.0",
  "type": "module",
  "exports": {
    ".": "./src/index.ts",
    "./tui": "./src/tui.tsx",
    "./gui-experimental": "./dist/gui-experimental.cjs",
    "./rpc": "./src/rpc.ts"
  },
  "files": ["src", "dist"],
  "dependencies": {
    "@opencode/plugin": "latest"
  }
}
```
- Server (. or ./server) runs in the OpenCode server with @opencode/plugin. It adds tools, hooks,
  integrations, commands, and agents. See Server, or Effect plugins for the Effect API.
- TUI (./tui) runs in the terminal UI with @opencode/plugin/tui. See TUI.
- GUI (./gui-experimental) runs its setup in every OpenCode Desktop window and its main in the desktop app's
  main process, with @opencode/plugin/gui. See GUI.
- RPC (./rpc) is a typed contract that the server part implements and the other parts and clients call. See RPC.

The plugin's id comes from its server part's Plugin.define. A package with a GUI part and no server part takes its
package name (or a local directory's name) as its id. A TUI part declares its own id; a GUI part declares none and
takes the plugin's.

## Load
Plugins under .opencode/plugins/ load automatically, like the local example above. To load published packages or
plugin directories from other locations, add them to plugins in opencode.json(c):
```
{
  "$schema": "https://opencode.ai/config.json",
  "plugins": [
    "opencode-acme-plugin",
    "opencode-acme-plugin@1.2.0",
    "@acme/opencode-plugin",
    "./plugins/local",
    "../shared/plugin",
    "/absolute/path/plugin",
    "file:///home/me/plugins/local",
    {
      "package": "@acme/opencode-plugin",
      "options": {
        "agent": "reviewer",
        "strict": true,
      },
    },
  ],
}
```
One entry loads every part. The TUI loads the TUI parts of the plugins its server loads, and OpenCode Desktop loads
the GUI parts of the plugins in your global opencode.json(c).
A package with only a TUI part goes in cli.json instead.
A local plugin directory with a package.json name and exports loads its parts through them, like the published
package. Without them, it uses file names at its root: server (else index), tui, and rpc with a .ts,
.tsx, or .js extension, and gui-experimental.cjs (or .js).
See Configure plugins for more loading and configuration options.

## Publish
A published plugin is an npm package with the package.json above. Its parts use the same default exports as a local
plugin.
```
npm publish
```
Export ./rpc when other plugins and clients should import your RPC contract without loading
your implementation.
Build the GUI bundle before you publish, and include it through files. See Build the bundle.
Use versions compatible with the OpenCode release you target, and test the installed package, not only a
workspace-linked copy. Publish a compatible plugin update when you adopt a newer API contract.
