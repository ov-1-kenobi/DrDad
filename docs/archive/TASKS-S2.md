# Archived tasks - story S2
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T2.1 - Add web-tools convention line to all 5 template CLAUDE.md files   (Story S2)
- **Goal:** Every scaffolded project's CLAUDE.md steers the model to `local-tools`' `web_search` /
  `ingest_url` instead of the inert built-in WebSearch/WebFetch (which are Anthropic-server-side and do not
  work against local Ollama).
- **Touches:** `templates\dotnet\CLAUDE.md`, `templates\python\CLAUDE.md`, `templates\embedded\CLAUDE.md`,
  `templates\generic\CLAUDE.md`, `templates\unity\CLAUDE.md`
- **Do:** Under each file's "Working agreement" section, add this identical line (verbatim, ASCII only):
  > Web search / URL lookup: use the `local-tools` `web_search` / `ingest_url` tools, NOT the built-in
  > WebSearch/WebFetch (those need Anthropic and don't work against local Ollama). For grounding,
  > `web_search` to find, then `ingest_url` to fetch + persist into the RAG.
- **Acceptance:** All 5 template CLAUDE.md files contain this line, each naming `web_search` and
  `ingest_url` and saying NOT to use the built-in WebSearch/WebFetch (AC1 + AC2 from Story S2), and the
  validation gate still passes (AC3).
- **Depends on:** none
- **Context:** Markdown-only change; the wording must be identical across all 5 files per the story's
  "Behavior" section - this is not a place for per-template rewording.

