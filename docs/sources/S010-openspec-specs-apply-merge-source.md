# S010 - OpenSpec merge builder source (how a delta is merged into a main spec) and its delta parser

- Title: OpenSpec - src/core/specs-apply.ts (findSpecUpdates, buildUpdatedSpec, writeUpdatedSpec,
  retireSpec, buildSpecSkeleton), with the delta parser it calls
- Publisher: Fission-AI/OpenSpec repository (the tool's own source code) and the published npm
  package @fission-ai/openspec 2.2.0 (the compiled build of the same code)
- URL: https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/src/core/specs-apply.ts
- Sibling pages folded into this capture (all read 2026-11-25):
  - https://app.unpkg.com/@fission-ai/openspec@2.2.0/files/dist/core/specs-apply.js
    (the compiled 2.2.0 build of the same file, complete)
  - https://app.unpkg.com/@fission-ai/openspec@2.2.0/files/dist/core/parsers/requirement-blocks.js
    (parseDeltaSpec, parseRemovedNames, parseRenamedPairs, extractRequirementsSection,
    diffScenarioNames - the functions question 1 could not read)
  - https://app.unpkg.com/@fission-ai/openspec@2.2.0/files/dist/core/parsers/spec-structure.js
    (findMainSpecStructureIssues)
  - https://app.unpkg.com/@fission-ai/openspec@2.2.0/files/dist/core/validation/constants.js
    (the Purpose placeholder text and one validation message)
- Fetched: 2026-11-25
- Published: undated (source file, no date or version line). The sibling pages are files of package
  version 2.2.0, whose release record is dated 2026-11-24 (see S008).
- Read at: branch `main` on 2026-11-25 for the first URL; package 2.2.0 for the siblings.
- WHY TWO ROUTES: the raw fetch of specs-apply.ts stopped at about line 733 of the source (inside a
  comment that names HTML tags, which the fetcher treats as markup and drops with everything after
  it). Everything up to and including `buildUpdatedSpec` was read from `main`. The rest of the file
  (`retireSpec`, `writeUpdatedSpec`, `buildSpecSkeleton`, the Purpose helpers) was read from the
  compiled 2.2.0 build, where the same text arrived whole. Five distinctive message strings from
  the `main` half were found unchanged in the 2.2.0 build. Whether `main` has moved past 2.2.0 in
  the second half since the release was NOT checked.
- Capture note: this is a structured ASCII RENDERING of the logic, not a copy of the source. Message
  strings are quoted as the code builds them, with `${...}` template slots written as `<spec>`,
  `<name>`, `<line>` and so on (those stand-ins are the capturer's). Typographic dashes and arrows
  in comments and console output are written `-` and `->`; the warning glyph the tool prints before
  "Warning:" is omitted. `<spec>` is the capability id relative to the specs root, e.g. `web` or
  `platform/session-layout`.

## What the module is

Header comment (source text): "Spec Application Logic. Extracted from ArchiveCommand to enable
standalone spec application. Applies delta specs from a change to main specs without archiving."

Functions exported by the 2.2.0 build: `findSpecUpdates`, `buildUpdatedSpec`, `writeUpdatedSpec`,
`retireSpec`, `finalizeRetiredSpec`, `pruneEmptyDirs`, `buildSpecSkeleton`. No exported function
applies a whole change in one call; the callers seen are `ArchiveCommand` (S011) and the
validator's dry run (S004).

## findSpecUpdates(changeDir, mainSpecsDir)

- Discovers delta specs recursively under `<changeDir>/specs/`. A delta at
  `specs/<id>/spec.md` targets `<mainSpecsDir>/<id>/spec.md`; nested ids keep their relative path
  (code comment cites issue #1353).
- For each one it records `exists` (does the target main spec exist) and trusted root paths.
- Refusal: "Path is outside the allowed directory: <path>".
- A capability directory that is a link leaving the project is allowed but announced:
  "Capability '<name>' links outside the project; writing to <root>".

## buildUpdatedSpec(update, changeName, { silent }) - builds, never writes

Returns `{ rebuilt, counts { added, modified, removed, renamed }, warnings, noRequirementBlocks,
unaccountedContent }`. It reads the delta file and the target main spec and returns the rebuilt
text; it writes nothing. Every refusal below is a thrown Error, so ONE failing check aborts the
build of that spec. Steps, in the order the code runs them:

### 1. Refusals that depend only on the delta file

1. Unpaired rename line:
   "<spec> validation failed - RENAMED entry on line <line> has no matching <TO|FROM>: for header
   \"### Requirement: <name>\". Write each rename as a FROM: line followed immediately by its TO:
   line."
2. A requirement under an unrecognized `## ... Requirements` header (e.g. `## DEPRECATED
   Requirements`):
   "<spec> validation failed - requirement \"<name>\" (line <line>) is under \"## <section>\",
   which is not a delta section, so it would not be applied. Move it under
   ADDED/MODIFIED/REMOVED/RENAMED Requirements."
3. WARNING only, for a requirement under a prose section or above the first `## `:
   "<spec> - requirement \"<name>\" (line <line>) is <under \"## <section>\" | above the first
   \"## \" section>, which is not a delta section, so it was not applied. Move it under
   ADDED/MODIFIED/REMOVED/RENAMED Requirements."
4. WARNINGS for text the merge does not carry:
   "<spec> - frontmatter (line 1) is not carried into the main spec. It stays with the change."
   "<spec> - <text above the first \"## \" section | text before the first requirement in
   \"## <section>\" | section \"## <section>\"> (line <line>) is not carried into the main spec."
   (Code comment: "Archive carries requirement blocks only; name any other text it leaves behind.")
5. Duplicates inside one section:
   "<spec> validation failed - duplicate requirement in ADDED for header \"### Requirement: <name>\""
   "<spec> validation failed - duplicate requirement in MODIFIED for header \"### Requirement: <name>\""
   "<spec> validation failed - duplicate requirement in REMOVED for header \"### Requirement: <name>\""
   "<spec> validation failed - duplicate FROM in RENAMED for header \"### Requirement: <name>\""
   "<spec> validation failed - duplicate TO in RENAMED for header \"### Requirement: <name>\""
6. Cross-section conflicts:
   "<spec> validation failed - requirement present in multiple sections (RENAMED and REMOVED) for
   header \"### Requirement: <from>\"" (compared case- and whitespace-insensitively; adds
   " (REMOVED spells it \"<variant>\")" when the spelling differs)
   "<spec> validation failed - when a rename exists, MODIFIED must reference the NEW header
   \"### Requirement: <to>\""
   "<spec> validation failed - RENAMED TO header collides with ADDED for \"### Requirement: <to>\""
   "<spec> validation failed - requirement present in multiple sections (<A> and <B>) for header
   \"### Requirement: <name>\"" for the pairs MODIFIED+REMOVED, MODIFIED+ADDED, ADDED+REMOVED
   (only the first conflict found is reported).
7. Nothing to do:
   "Delta parsing found no operations for <spec>. Provide ADDED/MODIFIED/REMOVED/RENAMED sections
   in change spec."

### 2. Load the target, or start a new spec

- Target exists: it is read. A `## Purpose` in the delta is NOT applied; when the main spec has a
  different Purpose the tool warns: "<spec> - delta Purpose ignored; <spec> already has one. Edit
  <target path> directly to change it."
- Target missing (only ENOENT / ENOTDIR count as missing; any other read error is rethrown - code
  comment: "An unreadable target is not a new spec"):
  - MODIFIED or RENAMED present -> refusal: "<spec>: target spec does not exist; only ADDED
    requirements are allowed for new specs. MODIFIED and RENAMED operations require an existing
    spec."
  - REMOVED present -> warning, not refusal: "<spec> - <n> REMOVED requirement(s) ignored for new
    spec (nothing to remove)."
  - The base text becomes a skeleton (buildSpecSkeleton):

        # <spec> Specification

        ## Purpose

        <purpose body>

        ## Requirements

    where the purpose body is the delta's own `## Purpose` body when it has one, otherwise the
    placeholder "TBD - created by archiving change <changeName>. Update Purpose after archive."
    (constants PURPOSE_PLACEHOLDER_PREFIX = 'TBD - created by archiving change ' and
    PURPOSE_PLACEHOLDER_SUFFIX = '. Update Purpose after archive.').
  - A delta Purpose that would make the new spec unreadable (it contains an HTML comment opener, a
    heading, an unterminated fence) is dropped in favour of the placeholder with the warning
    "<spec> - delta Purpose ignored (it would leave the new spec unreadable); wrote the placeholder
    Purpose instead."
  - A carried Purpose under 50 characters warns: "<spec> - carried Purpose is under 50 characters;
    openspec validate --strict reports it as too brief."

### 3. Refuse a structurally broken main spec (findMainSpecStructureIssues)

Refusal: "<spec>: target spec is structurally invalid and cannot be updated until fixed:" followed
by one "line <n>: <message>" per issue. The three issue kinds and their messages:

- delta header inside a main spec: "Main spec contains delta header \"<header>\". Delta headers
  are only valid inside openspec/changes/<name>/specs/<capability-path>/spec.md and truncate the
  parsed ## Requirements section."
- requirement outside the Requirements section: "Requirement header \"<header>\" appears outside
  the main ## Requirements section. Main specs only parse requirements inside that section, so
  this requirement is currently invisible to validate, list, and archive."
- duplicate requirement in the main spec: "Requirement header \"<header>\" duplicates the
  requirement declared on line <n>. Requirement names must be unique so spec updates cannot
  discard one block while updating another."

### 4. Index the main spec

`extractRequirementsSection` splits the main spec into five slices: `before` (everything above
`## Requirements`: title, Purpose, any other section), `headerLine` (the `## Requirements` line),
`preamble` (text between that line and the first requirement), `bodyBlocks` (one block per
`### Requirement:` header, running to the next requirement header or the next `## ` header) and
`after` (every later `## ` section). When the file has no `## Requirements` header an empty one is
appended at the end. Blocks are keyed by normalized name; matching is case-sensitive.

### 5. Apply the four operations - code comment: "Apply operations in order: RENAMED -> REMOVED -> MODIFIED -> ADDED"

All four run against an in-memory map; each later operation sees the result of the earlier ones.

RENAMED (each FROM/TO pair, in delta order):

- FROM not in the spec and TO present -> skipped silently as already applied (code comment: "the
  rename was already synced to the baseline (early-sync pattern) - re-applying it is a no-op, not
  a failure"), UNLESS a case/whitespace variant of FROM still exists, which is refused:
  "<spec> RENAMED failed for header \"### Requirement: <from>\" - source not found, but
  \"### Requirement: <existing>\" exists; fix the header to match it exactly"
- FROM not in the spec and TO absent -> refusal:
  "<spec> RENAMED failed for header \"### Requirement: <from>\" - source not found"
- FROM present and TO already present -> refusal:
  "<spec> RENAMED failed for header \"### Requirement: <to>\" - target already exists"
- TO differs from another existing requirement only in case or spacing -> refusal:
  "<spec> RENAMED failed for header \"### Requirement: <to>\" - \"### Requirement: <existing>\"
  already exists and differs only in case or spacing; choose a distinct name"
- Otherwise the block's first line is rewritten to `### Requirement: <to>`; the body is kept
  unchanged and the block keeps its position in the file.

REMOVED (each name, in delta order):

- Name present -> the whole block is deleted.
- Name absent -> NOT a failure. Warning: "<spec> - REMOVED requirement \"<name>\" is not in the
  current spec; treating it as already removed." (no warning for a new spec, which was warned
  about once above).
- Name absent but a case/whitespace variant exists -> refusal:
  "<spec> REMOVED failed for header \"### Requirement: <name>\" - not found, but
  \"### Requirement: <existing>\" exists; fix the header to match it exactly"

MODIFIED (each block, in delta order):

- Name absent -> refusal: "<spec> MODIFIED failed for header \"### Requirement: <name>\" - not
  found"
- First line of the delta block is not that requirement's header -> refusal:
  "<spec> MODIFIED failed for header \"### Requirement: <name>\" - header mismatch in content"
- The current block has a scenario name the delta block lacks -> refusal:
  "<spec> MODIFIED failed for header \"### Requirement: <name>\" - current spec contains
  scenario(s) not present in the modified block: \"<scenario>\", ... The modified block has <n>
  scenario(s); the current spec has <m> scenario(s). <It adds none. | It adds <k> scenario(s) not
  in the current spec: ...> Refresh the change spec before archiving to avoid dropping scenarios."
  The comparison is by scenario NAME and counts duplicates; scenario BODIES are not compared.
- Otherwise the delta block REPLACES the current block whole (`nameToBlock.set(key, mod)`). It is
  counted as modified only when the text differs after trimming and line-ending normalization
  (identical content means "already synced" and is not counted).

ADDED (each block, in delta order):

- Name already present with identical content (after trim and line-ending normalization) ->
  skipped silently as already synced.
- Name already present with different content -> refusal:
  "<spec> ADDED failed for header \"### Requirement: <name>\" - already exists"
- Name differs from an existing requirement only in case or spacing -> refusal:
  "<spec> ADDED failed for header \"### Requirement: <name>\" - \"### Requirement: <existing>\"
  already exists and differs only in case or spacing; use MODIFIED with that exact header to
  change it, or choose a distinct name"
- Otherwise the block is added. These checks run against the spec as it stands AFTER the rename,
  remove and modify steps, so an ADDED may reuse a name this same delta removed or renamed away.

### 6. Recompose

- Requirements keep the ORIGINAL order of the main spec. A renamed block stays in its slot; a
  modified block replaces the old one in place; a removed block drops out; newly ADDED blocks are
  appended after all existing ones, in delta order.
- `before`, the `## Requirements` header line, the preamble and `after` are carried over. Runs of
  blank lines are collapsed to one outside fenced code blocks; the file ends with one newline.
- Warning when a replaced or removed block carried text under a heading the parser did not treat
  as a boundary: "<spec> - \"<heading>\" sits inside requirement \"<name>\" and goes with it. Move
  it under its own requirement, or above `## Requirements`, to keep it."
- Nothing else is written into the rebuilt text: no change name, no date, no marker on the
  requirement that changed (the capturer's reading of the recompose code; the one place a change
  name reaches a main spec is the placeholder Purpose of a NEW spec, above).

## writeUpdatedSpec(update, rebuilt, counts, options)

- Creates the target directory if needed.
- Keeps the line-ending convention the existing file used (code comment: the parsers normalize to
  LF, and a Windows checkout would otherwise see every line change); a new file is written LF.
- Runs the caller's `beforeMutate` hook, then re-checks that the target is still the file that was
  verified; refusal: "Spec target for '<spec>' changed before it could be written: <path>".
- Writes the file in place (`fs.writeFile` on the resolved target; not a temp-file-and-rename).
- Prints "Applying changes to openspec/specs/<spec>/spec.md:" then, for non-zero counts,
  "  + <n> added", "  ~ <n> modified", "  - <n> removed", "  -> <n> renamed".

## retireSpec (deleting a spec whose last requirement was removed)

Deletes the capability's `spec.md` (optionally by renaming it aside first so the caller can verify
and roll back) and prunes directories left empty, never above the specs root. Refusals name the
capability, e.g. "Could not retire capability '<spec>': <target> resolves outside <specsDir>.
Remove the external file by hand, or replace the symlink and rerun." Prints "Retiring
openspec/specs/<spec>/spec.md: all requirements removed." The caller gates it on the change's
`retire_capabilities: true` marker (S011).

## The delta parser (requirement-blocks.js, package 2.2.0) - line syntax

- Requirement header: `/^###\s*Requirement:\s*(.+)\s*$/i`.
- Name normalization: drop an ATX closing run of `#` (only when preceded by a space or tab), then
  trim. Matching is case-sensitive. A separate fold (lowercase, whitespace runs to one space) is
  used only to detect typos.
- A UTF-8 BOM is stripped, CRLF/CR become LF, a leading frontmatter block is blanked, and lines
  inside fenced code blocks are never read as structure.
- Sections: every `## ` line opens one. The four delta titles are matched case-insensitively;
  a title repeated in one file (or written in two cases) has ALL its bodies applied.
- ADDED / MODIFIED bodies: blocks from a `### Requirement:` header to the next such header or the
  next `## ` header.
- REMOVED entries - two accepted spellings, per line:
  - a header line matching the requirement header regex above (`### Requirement: Name`);
  - a bullet matching `/^\s*[-*+]\s*`?###\s*Requirement:\s*(.+?)`?\s*$/` - any of the three
    bullet markers, optional backticks, and the `### Requirement:` text REQUIRED inside the bullet.
  A bullet holding only a bare name matches neither form and is not read as a removal (the
  capturer's reading of the two patterns). The REMOVED section's blocks are also kept whole, so
  Reason / Migration text under a header survives parsing, but the merge uses the names only.
- RENAMED entries, per line:
  - FROM: `/^\s*[-*+]?\s*FROM:\s*`?###\s*Requirement:\s*(.+?)`?\s*$/`
  - TO:   `/^\s*[-*+]?\s*TO:\s*`?###\s*Requirement:\s*(.+?)`?\s*$/`
  The bullet is optional (any of `-`, `*`, `+`), the backticks are optional, and the
  `### Requirement:` prefix is REQUIRED. These two patterns carry no case-insensitive flag, so
  `FROM:` / `TO:` / `Requirement:` are matched as written (the capturer's reading).
  A pair is a FROM followed by a TO with no second FROM between. Reported as unpaired (and refused
  by the merge, above): a FROM displaced by another FROM, a TO with no pending FROM, a FROM still
  pending at the end of the section. Pairs never span two copies of the section.
- Scenario comparison (diffScenarioNames): compares the scenario NAMES of the current block and the
  MODIFIED block in both directions, counting duplicates. Source comment: "a MODIFIED requirement
  replaces the whole block, so every name there would be dropped from the main spec."

## Constants read (constants.js, package 2.2.0)

    PURPOSE_PLACEHOLDER_PREFIX = 'TBD - created by archiving change '
    PURPOSE_PLACEHOLDER_SUFFIX = '. Update Purpose after archive.'
    VALIDATION_MESSAGES.SPEC_NO_REQUIREMENTS = 'Spec must have at least one requirement'
