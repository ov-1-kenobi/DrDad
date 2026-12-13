# Source: https://opencode.ai/docs/cli/commands/
<!-- Captured 2026-12-13 with ingest_url for Q8 of the 2026-12-12 topic (OpenCode's hooks): the run mode
     with no person at the keyboard (opencode run, --standalone, --format json, --auto, --archived), and the
     server, api and session commands a test suite could drive. Publisher: OpenCode documentation site
     (opencode.ai), "CLI > Commands". Page carries no date: published = undated.
     EXCERPT. KEPT: intro, run (incl. CI), session, plugin, serve, service, reload, api, acp, debug.
     OMITTED (marked "[omitted]"): mini, auth, models, mcp, stats, pair, upgrade, uninstall. The CI example's
     secret line is reduced to the variable NAME.
     Transcription notes: navigation text and Copy-button labels dropped; "$ " prompts kept; code blocks
     marked with ```; non-ASCII replaced with ASCII (curly apostrophes -> '). The CLI intro page
     (https://opencode.ai/docs/cli/) adds, in its "Automation" and "Background service" sections:
     "opencode run ... is designed for scripts, CI jobs, and other workflows that need model output directly
     in the terminal"; by default OpenCode discovers or starts one shared background server per user
     account that owns sessions, configuration, integrations, permissions and tool execution; --standalone
     runs with a private server and --server <url> connects to a given one. That page was not captured
     separately. -->

CLI commands

Every command accepts --help for its full flag list, for example opencode run --help. Some server-backed commands
accept --standalone to run a private server or --server <url> to target a specific one; check the command's help for
its supported flags.

## run
Sends a message and prints the reply without opening the interactive interface.
```
$ opencode run "Explain this repository"
```
### CI
In CI, pass a provider API key as a secret and use standalone mode so the private server receives it. For example,
this GitHub Actions job reviews the checked-out repository:
```
name: OpenCode review
on: [pull_request]

jobs:
  review:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - run: npm install --global @opencode/cli
      - run: opencode run --standalone --model anthropic/claude-sonnet-5-5 "Review this repository for correctness and summarize any issues."
        env:
          ANTHROPIC_API_KEY: [taken from the CI secret store]
```
Choose a model.
```
$ opencode run --model anthropic/claude-sonnet-5-5 "Refactor parseToken"
```
Continue the last session.
```
$ opencode run --continue "Now handle the expired case"
```
Emit newline-delimited JSON for scripts.
```
$ opencode run --format json "List the TODO comments"
```
Attach files to the message.
```
$ opencode run --file src/server.ts --file src/client.ts "Review these for bugs"
```
Run with a specific agent.
```
$ opencode run --agent build "Fix the failing test"
```
Continue a specific session.
```
$ opencode run --session ses_4f2a1c "Check edge cases"
```
Auto-approve permissions that are not explicitly denied.
```
$ opencode run --auto "Fix the failing test"
```
Create the session archived so scripted or CI runs stay out of session lists and the inbox. The session still exists:
opencode session list includes it, and you can open it by ID.
```
$ opencode run --archived "Review this diff"
```
View all subcommands and flags.
```
$ opencode run --help
```

[omitted: mini]

## session
Manages sessions.
```
$ opencode session list
$ opencode session list --max-count 20 --format json
$ opencode session delete ses_9c1b08
$ opencode session export ses_4f2a1c
$ opencode session export ses_4f2a1c --sanitize
$ opencode session import session.json
$ opencode session import session.json --directory ~/code/project
```
(Delete removes a session and its child sessions; export prints session data as JSON; --sanitize redacts sensitive
transcript and file data.)

[omitted: auth, models, mcp]

## plugin
Manages plugins.
```
$ opencode plugin list
$ opencode plugin list --builtin
$ opencode plugin add @example/opencode-tui
$ opencode plugin check
$ opencode plugin update
$ opencode plugin remove @example/opencode-tui
```
(--builtin includes built-in server plugins; add installs a plugin and adds it to the global configuration.)

[omitted: stats]

## serve
Starts the API and web server. See Web.
```
$ opencode serve
$ opencode serve --hostname 0.0.0.0 --port 4096
$ opencode serve --cors https://app.example.com
```

[omitted: pair]

## service
Manages the background server. See Web.
```
$ opencode service start
$ opencode service restart
$ opencode service status
$ opencode service stop
$ opencode service get hostname
$ opencode service set hostname 0.0.0.0
$ opencode service set cors https://app.example.com
$ opencode service set env OPENCODE_LOG_LEVEL DEBUG
$ opencode service unset hostname
```

## reload
Reloads configuration without restarting the server. Running sessions continue with fresh services at the next step
boundary.
```
$ opencode reload
```

## api
Makes a request to the running server.
```
$ opencode api GET /api/session
$ opencode api session.list --param limit=10
$ opencode api session.create --data '{"title": "New session"}'
$ opencode api GET /api/session -H "accept: application/json"
```

## acp
Starts an Agent Client Protocol server over stdin and stdout for editor integrations. It runs until the client closes
the connection.
```
$ opencode acp
```

## debug
Provides debugging and troubleshooting tools.
```
$ opencode debug agents
$ opencode debug config
$ opencode debug heap-dump
$ opencode debug heap-dump --directory ./snapshots
$ opencode debug paths
$ opencode debug paths db
```
(config lists configuration sources; heap-dump writes a heap snapshot of the running background server.)

[omitted: upgrade (example: opencode upgrade 2.0.21 --method bun), uninstall]
