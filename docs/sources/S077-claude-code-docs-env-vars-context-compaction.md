# S077 - Claude Code docs - Environment variables (excerpt: context-window and compaction variables)

- Title: Environment variables - Claude Code Docs
- Publisher: Anthropic (code.claude.com, the vendor's own documentation)
- URL: https://code.claude.com/docs/en/env-vars
- Fetched: 2026-12-15
- Published: undated - the page carries no date. Its newest "Requires" line names Claude Code v2.1.337.
- Capture note: EXCERPT, ASCII-rendered (curly quotes straightened). The page's variable table came through the fetch as
  one run-on line; only the rows that bear on the question are kept here, one per bullet, in the page's wording. The raw
  ingest of the whole page was written to `docs/web/https---code-claude-com-docs-en-env-vars-d563a373.md`.
- Captured for: T79.9 - does Claude Code read a setting or environment variable that declares an UNKNOWN model's
  context window, or makes it auto-compact before a given size? Also checks each candidate the caller named.

---

- **CLAUDE_CODE_MAX_CONTEXT_TOKENS** - Override the context window size Claude Code assumes for the active model. As of
  v2.1.193, how it applies depends on how Claude Code resolves the model ID; see Correct the window for a gateway or
  custom model ID. Use this when routing to a model through ANTHROPIC_BASE_URL whose context window does not match the
  built-in size for its name
- **CLAUDE_CODE_AUTO_COMPACT_WINDOW** - Set the auto-compact window, which is how full the context gets before
  compaction, to a token count of 100000 or more. Suffixed values such as 200k require v2.1.304 or later. For precedence
  over the other ways to set the window, see Set the auto-compact window
- **CLAUDE_AUTOCOMPACT_PCT_OVERRIDE** - Set the percentage (1-100) of the auto-compact window at which auto-compaction
  triggers. Lower values compact earlier in that window, and higher ones stop at its default threshold. It applies only
  in sessions that compact before the model's context limit. On native 1M models outside cloud sessions, it makes the
  default window 1M. Applies to both main conversations and subagents
- **CLAUDE_CODE_DISABLE_UNKNOWN_MODEL_WINDOW_ENFORCEMENT** - Set to 1 to skip proactive auto-compaction when Claude Code
  doesn't recognize the model ID, such as an LLM gateway alias. Without this variable, Claude Code compacts at the
  context window it assumes for the ID. CLAUDE_CODE_MAX_CONTEXT_TOKENS can correct the assumed window instead; see
  Correct the window for a gateway or custom model ID for when each variable applies. Requires Claude Code v2.1.223 or
  later
- **DISABLE_AUTO_COMPACT** - Set to 1 to disable automatic compaction, along with idle compaction. The manual /compact
  command remains available. Use when you want explicit control over when compaction occurs. Overrides the
  autoCompactEnabled setting
- **DISABLE_COMPACT** - Set to 1 to disable all compaction, including /compact [...]
- **CLAUDE_CODE_MAX_OUTPUT_TOKENS** - Set the maximum number of output tokens for most requests. Defaults and caps vary
  by model; see max output tokens. Claude Code lowers a value above a model's cap to the cap. For a model ID Claude Code
  can't resolve to a model it knows, the default is 32000 and the cap is 128000
- **ANTHROPIC_CUSTOM_MODEL_OPTION** - Model ID to add as a custom entry in the /model picker. Use this to make a
  non-standard or gateway-specific model selectable without replacing built-in aliases. See Model configuration
- **ANTHROPIC_CUSTOM_MODEL_OPTION_NAME** - Display name for the custom model entry in the /model picker. [...]
- **ANTHROPIC_CUSTOM_MODEL_OPTION_SUPPORTED_CAPABILITIES** - Comma-separated list of capabilities the custom model
  supports, for example effort,thinking. See Model configuration

(No ANTHROPIC_CUSTOM_MODEL_OPTION_* row on this page names a context window.)
