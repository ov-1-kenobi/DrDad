# Security

DrDad is a development harness that runs on your machine. Where the model runs depends on the install mode
(Cloud is the default), and so does what leaves the machine - see "What leaves your machine, per mode" below.
Its security posture is a design goal, not an afterthought.

## What the kit does for you

- **Credential scanning.** `scan-secrets` runs before content reaches git (a pre-commit hook) or the RAG
  index. It never prints the matched value - only file, line, a pattern name, and a fingerprint. AWS keys,
  GitHub PATs, Slack/Google/Anthropic/Azure tokens, PEM private keys and JWTs are covered.
- **It never commits secrets**, and `package-kit` excludes reference drops from any published copy.
- **It will not weaken your machine to pass a build.** If a build is blocked by Windows App Control,
  AppLocker, or WDAC, the kit STOPS and reports it as an environment decision for you to make. Its agents
  are explicitly forbidden from stopping security services, adding Defender exclusions, editing policy, or
  relaunching as admin to force past a block. A real run tried all of those before this was enforced; it is
  now a tested gate.

## What leaves your machine, per mode

The install mode decides where the agent loop runs, and with it what is sent off this machine. On a machine
with no earlier install, `install.ps1` with no flag installs Cloud (the default); `-Hybrid` and `-Local`
select the other two. A no-flag re-run keeps an installed Hybrid or Local mode, and `-Cloud` switches back.

- **Cloud** (the default). The agent loop talks to Anthropic's API under your own Anthropic login. Your
  prompts, the code and documents the agent reads, and the results of the tools it runs are sent there. The
  kit handles no credential for this: the installer removes `ANTHROPIC_BASE_URL`, `ANTHROPIC_AUTH_TOKEN` and
  `ANTHROPIC_API_KEY` from the settings it installs, and Claude Code uses its normal login. The document
  index, embeddings and image description are not sent to Anthropic by the kit: the `local-tools` server
  runs them against Ollama at `OLLAMA_HOST` (`http://localhost:11434` unless you have set it). If you point
  `OLLAMA_HOST` at another machine, document text, images and `local_generate` prompts go to that machine.
  What a search or an image description returns to the agent is a tool result, and goes to Anthropic with
  the rest.
- **Hybrid.** The agent loop talks to Anthropic exactly as in Cloud, and everything in the Cloud statement
  applies. In addition the `local_generate` tool is on (`LOCALTOOLS_HYBRID=1`): the text the cloud model
  hands to it is processed by a model on Ollama at the same `OLLAMA_HOST` address, and the draft that comes
  back is a tool result like any other.
- **Local.** The agent loop talks to Ollama at `http://localhost:11434` (`ANTHROPIC_BASE_URL` in the
  installed settings), not to Anthropic. Prompts, code and tool results go to that address. The kit's loop
  and its document index then need no connection, so this is the mode to use offline; everything listed
  under Every mode still applies, and needs a connection as described there. This document does not say
  that a Local install on a connected machine sends nothing to Anthropic: beyond the loop, that is Claude
  Code's behavior, governed by the four switches under Every mode.
- **Every mode.** The following holds whichever mode is installed.
  - **Web tools.** `web_search` and `ingest_url` reach the internet when they are called: `web_search` sends
    the query to Exa (`api.exa.ai`) ONLY when the environment variable `EXA_API_KEY` is set (with no key it
    makes no request), and `ingest_url` fetches the URL it is given. Any command
    or agent that calls them does the same; `/research`, `/design`, `security-agent`, `research-agent` and
    `corpus-agent` are examples. `dad corpus ingest <name> <url>` is the same fetch as `ingest_url`, run from
    the shell.
  - **Transcription and voice.** `transcribe_audio` (and audio indexing when `LOCALTOOLS_TRANSCRIBE_AUDIO` is
    on) and `voice.cmd` run a Python script through `uv`. Its first run downloads the script's Python
    packages and a Whisper model, so it needs a connection once; the audio itself is transcribed on this
    machine. `voice.cmd` hands each transcribed utterance to Claude Code, which sends it wherever the install
    mode sends the loop.
  - **Commands the agent runs.** The agent can also run shell commands. In every mode the installed settings
    set `defaultMode` to `acceptEdits` and put these on Claude Code's allow-list: file reads, searches, edits
    and writes; every `local-tools` tool (`web_search` and `ingest_url` included); and `dotnet`, `pytest`,
    `ruff`, `mypy`, `git`, `ollama`, `npm`, `pio`, `python`, `dad`, `powershell` and `pwsh` commands. The
    allow-list is what Claude Code runs without asking you first. A command the agent runs can reach the
    network (`git push`, `npm install`, a web request from PowerShell); this document does not list where
    such a command sends things. **This list is permissive on purpose, and it stays that way.** The kit's
    gates build, test and commit on every unit, and a permission prompt on each of those is what makes an
    agent stall and start improvising (the reason is recorded in `dad.cmd`'s header). The trade is yours to
    know about: the kit relies on its gates to catch a bad result, not on a prompt to stop a command. Narrow
    the list in your own `%USERPROFILE%\.claude\settings.json` if that trade is wrong for you; a re-install
    writes the kit's list back. `dad doctor -PrunePermissions` prunes the approvals a project has accumulated
    in its own `.claude\settings.local.json` (it shows each removal, asks, and keeps a backup).
  - **Install.** Installing reaches the network: model pulls (`ollama pull`), the NuGet restore inside
    `dotnet build`, an `npm` version check, and the VS Code extension, which is installed without asking when
    the `code` CLI is on PATH. When Claude Code is absent the installer asks `[Y/n]` and installs it unless
    you type an answer other than `y` or `yes`: it runs when you press Enter, when there is no console to ask
    on, and when you pass `-Yes`. When Claude Code is behind it asks `[y/N]` and updates it only if you answer
    `y` or `yes`, or pass `-Yes`. When Copilot CLI is already installed or you pass `-CopilotCli`, there is
    also an `npm` version check for `@github/copilot` and, if it is installed and behind, the same `[y/N]`
    update question (the installer never installs it when it is absent). `dad doctor` repeats the `npm`
    version check, for each harness it finds installed, every time it runs.
  - **The four switches.** The installed settings carry four switches in every mode -
    `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC`, `DISABLE_TELEMETRY`, `DISABLE_ERROR_REPORTING` and
    `DISABLE_AUTOUPDATER`, each set to `1`. The kit sets them; what they switch off is Claude Code's behavior,
    not the kit's.

## Reporting a vulnerability

If you find a security issue in DrDad's own code (the scripts, the C# MCP server, the installer, or the
templates), please report it privately rather than opening a public issue:

- Open a GitHub **security advisory** on the repository (Security tab -> Report a vulnerability), or
- contact the maintainers through the channel listed on the repository profile.

Include what you found, how to reproduce it, and the impact. We aim to acknowledge within a few days.

## Out of scope

- **Claude Code and Ollama** are separate projects with their own security processes - report issues in
  those to their respective maintainers.
- **What a model provider does with what it receives.** This document says where the kit sends things. What
  Anthropic's API or Ollama does with them is theirs to document.
- **Model behavior.** A model, cloud or local, can still write insecure application code; that is what the
  `security-agent` and the `Security review:` design gate exist to catch, but they are aids, not guarantees.
  Review generated code before you ship it.
- **If you paste a real secret into a session or a document**, treat it as compromised and rotate it. The
  scanner reduces the chance of committing one; it cannot un-see one you have already shared.
