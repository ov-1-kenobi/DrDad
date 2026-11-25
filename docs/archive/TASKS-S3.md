# Archived tasks - story S3
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T3.1 - Create templates\avalonia\CLAUDE.md   (Story S3)
- **Goal:** Add the `avalonia` project type so `/scaffold avalonia` is available (`/scaffold` auto-lists
  subfolders of `templates\`, skipping `_common`, so adding this one file is sufficient - no change to
  `scaffold.md` itself).
- **Touches:** `templates\avalonia\CLAUDE.md`
- **Do:** Model the file on `templates\dotnet\CLAUDE.md` (same section structure + the standard Modes
  block), Avalonia-flavored:
  - **Stack:** C# / .NET, Avalonia 11 (XAML), MVVM via CommunityToolkit.Mvvm.
  - **Design doc:** `docs/DESIGN.md` (uses `_common`, i.e. `templates\_common\.mcp.json` +
    `templates\_common\docs\DESIGN.md`).
  - **Placeholder convention:** MVVM - ViewModels with in-memory/mock data behind interfaces; design-time
    data for XAML previews; stub services; `// TODO` markers.
  - **Build / test / run:** `dotnet build` / `dotnet test` (control-level UI tests via
    `Avalonia.Headless.XUnit` or `.NUnit` with `[AvaloniaTestApplication]`; plain VM/service tests need no
    Avalonia setup) / `dotnet run` to view the UI.
  - **Human-in-loop (visual):** implement + write headless/logic tests, then hand the user a "run `dotnet
    run` and check" + Visual Inspection checklist - the human is the eyes for look/feel.
  - Same Modes block + Working agreement section as the other templates (including the T2.1 web-tools
    convention line).
  Re-confirm current Avalonia template/test package names via `web_search` / docs.avaloniaui.net before
  finalizing (scaffold command: `dotnet new install Avalonia.Templates` then
  `dotnet new avalonia.mvvm -o <name>`).
- **Acceptance:** `templates\avalonia\CLAUDE.md` exists with the Modes block + dotnet build/test/run + MVVM
  placeholder convention + the visual human-in-loop section, ASCII-only (AC1 + AC3 from Story S3).
- **Depends on:** none
- **Context:** Avalonia is C#/.NET (Devstral's lane per the story) but has a visual component, like
  Unity-lite - look/feel needs human eyes, hence the same human-in-loop pattern as the visual templates.

### [x] T3.2 - Add avalonia row to templates\README.md Types table   (Story S3)
- **Goal:** `templates\README.md`'s Types table lists `avalonia` alongside the other project types so it is
  discoverable in the docs, not just functionally available to `/scaffold`.
- **Touches:** `templates\README.md`
- **Do:** Add a row for `avalonia` to the Types table, consistent with the existing rows for
  dotnet/python/embedded/generic/unity.
- **Acceptance:** `templates\README.md`'s Types table lists `avalonia` (AC2 from Story S3).
- **Depends on:** T3.1
- **Context:** Same table already lists dotnet/python/embedded/generic/unity; this is a one-row addition,
  no structural change to the table.

