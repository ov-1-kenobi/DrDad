# S076 - Claude Code docs - Model configuration (excerpt: context window, auto-compaction, unrecognized model IDs)

- Title: Model configuration - Claude Code Docs
- Publisher: Anthropic (code.claude.com, the vendor's own documentation)
- URL: https://code.claude.com/docs/en/model-config
- Fetched: 2026-12-15
- Published: undated - the page carries no date. It documents behaviour up to at least Claude Code v2.1.340 (the newest
  version it names).
- Capture note: EXCERPT, ASCII-rendered (curly quotes straightened, the warning's middle dots written as " - ", the
  warning symbol written as "(!)"). Only the sections that bear on the context-window question are kept; the full page
  is at the URL. The raw ingest of the whole page was written to
  `docs/web/https---code-claude-com-docs-en-model-config-1c56a930.md`.
- Captured for: T79.9 - does Claude Code read a setting or environment variable that declares an UNKNOWN model's
  context window, or makes it auto-compact before a given size?

---

## Fix a mistyped model name (excerpt)

Either of these warnings means Claude Code doesn't recognize the model ID you set, and the ID nearly spells a model
name or alias it does recognize: [...]
- The ID is deliberate: leave it as it is. The session sends it as you wrote it. If the context window Claude Code
  assumes for it is wrong, correct the window

## Context window behind an LLM gateway

If you set ANTHROPIC_BASE_URL to an LLM gateway or another proxy, Claude Code gives each model it recognizes the same
context window the model has on the Anthropic API. [...]
Claude Code can't detect a lower limit that the gateway or the server behind it enforces. If your gateway rejects
requests above 200K tokens, set CLAUDE_CODE_AUTO_COMPACT_WINDOW=200000 in the environment that starts Claude Code, so
sessions on every model compact at that boundary.

## Set the auto-compact window (excerpt)

You can set the auto-compact window in these places:
- For the current model, in this session and later ones: run /autocompact with a value, like /autocompact 500k. Claude
  Code saves it to your user settings under the current model in modelSettings [...]
- For every model: set autoCompactWindow in a settings file, such as "autoCompactWindow": 200000 in
  ~/.claude/settings.json. [...]
- For one launch: start Claude Code with the --autocompact flag, such as claude --autocompact 500k. [...]
- In scripts and cloud environments: set CLAUDE_CODE_AUTO_COMPACT_WINDOW to a token count such as 200000. Unless Claude
  Code ignores the value, the variable takes precedence over the command, the flag, and the autoCompactWindow setting.

The command and the flag accept a window size of 100K tokens or more [...]
Whichever way you set the window, Claude Code caps it at the model's context window.

## Values and warnings for CLAUDE_CODE_AUTO_COMPACT_WINDOW (excerpt)

Warning "reads as <N> tokens, so Claude Code treats it as the 100k minimum" -> window the session uses: "The smaller of
100,000 tokens and your model's context window".
A number with no suffix is read as that many tokens, so CLAUDE_CODE_AUTO_COMPACT_WINDOW=200 means 200 tokens even though
/autocompact 200 means 200,000.

## Default auto-compact thresholds (excerpt)

If you don't set an auto-compact window, Claude Code compacts when the conversation reaches the model's context limit,
except in these sessions: [...]
- Sessions on a model ID Claude Code doesn't recognize, such as an LLM gateway alias, compact at the context window
  Claude Code assumes for the ID; see Correct the window for a gateway or custom model ID

## Correct the window for a gateway or custom model ID

Either of these warnings means Claude Code doesn't recognize your session's model ID and assumes the context window the
warning names:

    (!) Model "my-gateway-opus" isn't recognized - context assumed to be 1m tokens - ...
    Claude Code doesn't recognize the model "my-gateway-opus", so it assumes a context window of 1m tokens. Update
    Claude Code, or see https://code.claude.com/docs/en/model-config#correct-the-window-for-a-gateway-or-custom-model-id
    to set the window.

Claude Code auto-compacts the conversation to fit the assumed window, so if the warning names the model's real context
window, there is nothing to correct. Otherwise, give Claude Code the real window:
- A model newer than your Claude Code version: run claude update in your shell. [...]
- Your gateway's or provider's name for a model Claude Code knows: add a modelOverrides entry that maps the Anthropic
  model ID to your ID [...]. Either way, Claude Code then treats the ID as that model.
- A model with a 1M window: append [1m] to the ID where you set the model [...]
- Any other window: set CLAUDE_CODE_MAX_CONTEXT_TOKENS to the window size in tokens in the environment that starts
  Claude Code, such as CLAUDE_CODE_MAX_CONTEXT_TOKENS=400000. For an unrecognized ID that doesn't start with claude- and
  has no [1m] suffix, the variable takes effect on its own. For any other ID, check which IDs it applies to first.

Once Claude Code recognizes the ID or uses the window you gave it, the warning no longer appears when you start a
session on that ID.

## Which IDs CLAUDE_CODE_MAX_CONTEXT_TOKENS applies to

On an LLM gateway or other custom deployment, Claude Code can assume a context window for the model ID that differs from
the model's real window, whether or not it resolves the ID to a Claude model. Set CLAUDE_CODE_MAX_CONTEXT_TOKENS to the
window Claude Code should assume instead.
- If Claude Code doesn't recognize the ID and the ID doesn't contain [1m], the variable applies on its own and
  proactive compaction continues at the declared window. For an ID such as claude-sonnet-latest, this requires Claude
  Code v2.1.324 or later.
- If Claude Code doesn't recognize the ID and the ID contains [1m], in any casing, Claude Code assumes a 1M window for
  it. A value under 1M in the variable doesn't apply on its own. To correct the window while keeping proactive
  compaction, also set CLAUDE_CODE_DISABLE_1M_CONTEXT=1. [...]
- If the ID resolves to a model Claude Code recognizes, the variable takes effect only when you also set
  DISABLE_COMPACT, which disables all compaction.

## Pinned IDs (excerpt)

- An ID Claude Code can't match to a model: set the real window if the model behind the ID accepts less. Before
  v2.1.323, Claude Code assumed 200K by default, so on those versions append [1m] to the ID if the model accepts 1M.
