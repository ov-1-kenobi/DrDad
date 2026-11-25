# Archived tasks - story S45
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T45.1 - Rag.cs: reuse embeddings, skip an unchanged corpus, binary vectors, in-memory index, read old indexes   (Story S45)
- **Goal:** reindexing costs what changed; searching does not parse vectors from JSON.
- **Touches:** `local-tools/Rag.cs`, `local-tools/README.md`.
- **Acceptance:** `0.61.0 index: a reindex reuses unchanged chunks ...` passes; the measured table is in CHANGELOG 0.61.0.
- **Depends on:** none
- **Refs:** commit dd541c7.

