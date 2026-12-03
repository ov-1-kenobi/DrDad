# Change: c7-owner-answers
Status: APPLIED 2026-12-03 (human)
Design: docs/DESIGN.md
Created: 2026-12-03

## Why
C7 still says a proposal fence closes on exactly as many backticks and is silent on an empty section; the owner decided both on 2026-11-28 (OWNER QUEUE 10/14a and 11b/15), T46.27 and T46.28 built them, and C7 was to get the lines at the next unlock. This change pins what is already built; no new behaviour.

## What changes

### MODIFIED C7
Base: daa4df03d8f4
````
### C7: R49-R52 change proposal - file format, item boundaries, the Base hash, what apply writes
- **Status: DECIDED 2026-11-25 (human).** Amended 2026-11-26 (human), S53-S57: the owner's 17 answers to
  the open questions on R49-R52 and C7, and the answers 18-28 that followed the same day (docs/TASKS.md,
  Open questions, decided one question at a time), and the six task-map points decided the same day (the
  Impact block's forms, two validity rules, the refusal of a design that is not LOCKED, the insert position
  and the stamp's indent, the archived task bodies), are pinned in the bullets below; where an answer
  replaced a sentence, the sentence was rewritten. Amended 2026-11-28 (human), OWNER QUEUE answers 10/14a and
  11b/15 (docs/TASKS.md, Open questions, RESOLVED 2026-11-28; built by T46.27 and T46.28): the fence closing rule and the
  unclosed-fence fault in "Format", the ADDED item into an empty section in "What apply writes" and the missing-section
  refusal in "Order". Not yet implemented.
- **Decision:** one file per change, `docs/changes/<name>/proposal.md`. Operations are level-3 headings
  under `## What changes`; the Impact block is generated between two markers; an applied change lives in
  `docs/changes/archive/<YYYY-MM-DD>-<name>/` and that folder is not indexed.
- **Format:**
  ```
  # Change: <name>
  Status: PROPOSED
  Design: <path of the design document, relative to the project>
  Created: <YYYY-MM-DD>

  ## Why
  <one to three sentences>

  ## What changes

  ### MODIFIED <id>
  Base: <12 hex digits>
  <the complete new text of the item>

  ### ADDED <id>
  <the complete text of the new item>

  ### REMOVED <id>
  Base: <12 hex digits>
  Reason: <why it no longer holds>
  Migration: <what replaces it; what an existing project does>

  ## Impact
  <!-- change-impact:begin - written by dad change-impact; do not edit -->
  ...
  <!-- change-impact:end -->

  ## Follow-up
  - <YYYY-MM-DD> S<n>: no rework - <why>
  ```
  `Status:` is `PROPOSED` until the apply rewrites it as `APPLIED <YYYY-MM-DD> (human)`, which it does
  after the re-lock and BEFORE it moves the folder. Operation headings
  are matched exactly, upper case, one space, then the id; any other level-3 heading under
  `## What changes` is an error, as an unrecognised section is in OpenSpec [S004].
  The text of a REQUIREMENT (MODIFIED or ADDED) is written unfenced, exactly as it is to stand in the
  design. The text of a CONTRACT (MODIFIED or ADDED) is ONE fenced code block under the operation heading,
  the contract's own heading line included (`### C<n>: ...` or `#### C<n><letter>: ...`); the apply writes
  the fence's content verbatim, stamp lines excepted (see "Stamp lines" below). The fence opens with a line
  of three or more backticks and nothing else, and is closed by the NEXT line of AT LEAST that many backticks
  and nothing else; trailing whitespace is allowed on either line; backticks only, never tildes. A fence
  that is never closed runs to the end of the file: `dad change-impact` and `dad change-apply` refuse the
  proposal with the fault `unclosed fence at line <N>` (N the opener's line, 1-based) and do not add the
  `no ## What changes section` fault an open fence in `## Why` would otherwise cause. In the DESIGN a fence
  is read the same way, except that the opening line may be indented and may carry an info word after the
  backticks (no backtick in it); there too an unclosed fence runs to the end of the file, so no item starts
  after it. Three are enough when the contract's text holds no fence; when it holds one, the
  outer fence has more backticks than any fence inside it. `/change` always writes four. A line inside a
  fence is never a heading, so the rule on level-3 headings above is unchanged.
  The IMPACT BLOCK between the two markers is five lines, always all five and always in this order:
  `Affected ids:`, `Stories citing them:`, `Tasks citing them:`, `DONE work to review:` and
  `No story covers:`. A list that is empty is written `none` (`Tasks citing them: none`); the line is
  never left out and never left bare. Several entries on one line are separated by a comma and a space,
  and there is one entry per unit and id: a story that cites two affected ids is two entries
  (`S1 (DONE) cites R2, S1 (DONE) cites R3`). `Affected ids` are ordered R before C, then by number,
  then by letter (`R2, R10, C1, C1a, C2`) - not in the order of the operation headings. `No story covers:`
  lists only the ADDED ids that no story heading cites, not every ADDED id. An id is cited only as a
  whole word: a story whose heading cites `C1a` does not cite `C1`, and one that cites `R20` does not
  cite `R2`.
  `## Follow-up` belongs to the ARCHIVED proposal (R52): it comes after the Impact block's end marker and
  holds one line of exactly the shape shown per DONE story decided as needing no rework. The line is
  written by `/change follow-up <name>` with the reason the owner gave - never a reason of its own - or by
  the owner by hand. The other shape of "decided" is a task of that story whose `Refs:` line contains
  `change <name>`: the recogniser reads the `Refs:` lines of TASKS.md AND of
  `docs/archive/TASKS-S<n>.md` of that story, so a rework task that was closed and whose body
  `dad archive-tasks` moved keeps the `[change]` finding quiet.
- **Name:** `<name>` is lowercase kebab-case, `^[a-z0-9]+(-[a-z0-9]+)*$` (R49). `/change` never writes
  into a `docs/changes/<name>/` that exists. `dad change-impact` and `dad change-apply` both refuse a
  `<name>` that does not match that pattern, before any file is read.
- **Item boundaries:** a REQUIREMENT item starts at the line matching `^\s*[-*]\s*(\[[ x]\]\s*)?R<n>\s*:`
  (the pattern the ratchet counts) and runs to the line before the next requirement line, the next `## `
  heading or the end of the file, without trailing blank lines. A CONTRACT item starts at its heading
  (`### C<n>:` or `#### C<n><letter>:`) and runs to the line before the next heading of the same or a
  higher level, likewise without trailing blank lines; a `### C<n>` item therefore includes its lettered
  sub-contracts, and the END of an item is its last line that is not blank. That is the text the `Base:`
  hash covers and the text a MODIFIED or REMOVED replaces, for a contract as for a requirement. Blank
  lines after an item belong to no item: the apply keeps exactly ONE blank line between an item it wrote
  or inserted and the next heading, whatever stood there before.
- **Base hash:** the first 12 hex digits, lower case, of the SHA-256 of the item's text as UTF-8, where the
  text is the item's lines with trailing whitespace removed, joined with LF and with no final LF.
  The hash is of the item AS IT STANDS in the design: a stamp line an earlier apply wrote is one of the
  item's lines and is hashed with them (the stamp rule below concerns the text a proposal contributes,
  not the hash), so any apply that touched the item since makes the `Base:` stale.
  `dad change-impact` writes it under a MODIFIED or REMOVED heading that has no `Base:` line; a `Base:`
  line that is there is never rewritten. When it no longer matches the design, `dad change-impact` KEEPS
  the line, names the stale id and exits 1; the author rebases by hand (re-read the item, rewrite the
  proposal's text, delete the old `Base:` line; the next run writes a new one) and there is no `-Rebase`
  switch. `dad change-apply` recomputes it from the design and refuses on a mismatch, and refuses a
  MODIFIED or REMOVED operation that has no `Base:` line at all, naming the id and saying to run
  `dad change-impact <name>` first.
- **Validity of contract ids (R50):** an ADDED id is valid when it is free - it need not be the next free
  one. An ADDED `C<n><letter>` needs a parent `C<n>` that exists and is not a tombstone. No lettered id
  under a tombstoned `C<n>` is ever free. A proposal that names both a contract and one of its own
  sub-contracts is INVALID: `dad change-impact` exits 1 and names both ids. Two more rules hold for
  requirements and contracts alike, and each is INVALID, exit 1, with the id named: a MODIFIED or ADDED
  whose text does not begin with the item line of its OWN id - the requirement bullet of that `R<n>`,
  or as the first line of the fence the heading of that `C<n>` or `C<n><letter>` (a `MODIFIED R2`
  that carries the bullet of R5 would rename or duplicate an id, against invariant (ii)); and a MODIFIED
  or REMOVED that names a tombstone (the id is still in the design, but a MODIFIED would bring a removed
  item back). Whenever `dad change-impact`
  finds a proposal invalid or stale it writes NOTHING: the proposal is byte-identical and the faults go to
  the console.
- **Stamp lines:** a stamp line is a line of the shape the apply itself writes -
  `Amended <date> (human), change <name>.` or `Added <date> (human), change <name>.`, as a continuation
  line of a requirement or as a column-0 bullet under a contract heading. It is not part of the text a
  proposal contributes: the apply
  strips every stamp line the proposal's text carries and writes exactly ONE stamp, for this change.
  Every other line of the proposal's text is written verbatim. An item therefore shows its latest change
  only; the earlier ones are in git and in the archive folders.
- **What apply writes, REQUIREMENTS:** MODIFIED - the item is replaced by the proposal's text, verbatim
  but for stamp lines (its checkbox included: the author unticks a requirement whose new form is not
  built), followed by one line `Amended <date> (human), change <name>.` at the item's continuation indent:
  the indent of the text's second line when it has one, else the width of the first line's
  bullet-and-checkbox prefix (6 spaces for `- [ ] R2:`).
  ADDED - the item is inserted directly after the last line of the last requirement, with no blank line
  before it, followed by `Added <date> (human), change <name>.` at the indent found by the same rule. When
  the design holds no requirement item, it is the FIRST item of `## Requirements`: inserted directly after
  that section's last line that is not blank before the next `## ` heading (after any prose under the
  heading, or under the heading itself when the section is empty), with one blank line after it.
  REMOVED - the item is replaced by ONE line:
  `- R<n>: REMOVED <date> (human), change <name>: <Reason> Migration: <Migration>`.
- **What apply writes, CONTRACTS:** MODIFIED - the item is replaced by the content of the proposal's
  fence, verbatim but for stamp lines, and the stamp is the line directly under the item's heading: a
  column-0 bullet `- Amended <date> (human), change <name>.`, above the Status bullet. For a `### C<n>`
  the stamp sits under the parent's heading and not in a sub-contract. ADDED - the fence's content is
  inserted with `- Added <date> (human), change <name>.` directly under its heading, in the same way. An
  ADDED `C<n><letter>` goes at the END of its parent `### C<n>` item, which is the parent's last line
  that is not blank: after the parent's last sub-contract, or after the parent's own body when it has
  none. An ADDED `C<n>` goes after the last `### C` item of the Contracts section; when there is none it is
  the FIRST item of `## Contracts`, placed as an ADDED requirement into an empty `## Requirements` is. Position is by place in
  the file, not by letter order. In both cases the inserted item goes DIRECTLY after the previous item's
  last line: the apply puts no blank line before it, so an item inserted after one the apply did not
  touch follows it with none. REMOVED - the heading stays and the body becomes ONE line, a column-0
  bullet that does not repeat the id:
  `- REMOVED <date> (human), change <name>: <Reason> Migration: <Migration>`. The lettered sub-contracts
  of a REMOVED `### C<n>` go with it, and the line then names them after the change name:
  `- REMOVED <date> (human), change <name>, with C1a, C1b: <Reason> Migration: <Migration>`. The
  `, with ...` part is there only when the contract had sub-contracts. In all three cases exactly one
  blank line separates what the apply wrote or inserted from the next heading (Item boundaries).
- **Order (R51):** within the design, REMOVED, then MODIFIED, then ADDED [S010]. The run as a whole:
  (1) the name check, before any file is read; (2) every other refusal - not a git repository, a design
  whose `Status:` is not LOCKED (a DRAFT design is edited through `/design`), an invalid proposal, a missing or a stale `Base:`, an ADDED id that has been taken, an existing
  `docs/changes/archive/<YYYY-MM-DD>-<name>/`, uncommitted changes in the design file, an ADDED `R<n>` or
  `C<n>` into a design with no item of its kind and no `## Requirements` or `## Contracts` heading (the
  fault names the section); (3) the console
  check; (4) the question; and on yes (5) write the design - unlock, apply every operation, stamp;
  (6) the lock check, `source-stats -LockCheck`; (7) re-lock; (8) rewrite the proposal's `Status:` to
  `APPLIED <date> (human)`; (9) MOVE the folder to the archive; (10) reindex - the index the apply makes
  holds the amended design and not the applied proposal; (11) ONE commit; and last it prints
  `/change follow-up <name>` as the next step.
- **Status line and commit:** the design's `Status:` line after the apply is byte-identical to the line
  before it; there is no restamp. The ONE commit has the subject `change <name>: <ids>`: the ids in the
  order their operation headings appear in the proposal, each followed by its operation word in lower
  case, separated by a comma and a space (`change export-json: R2 modified, R4 added, R3 removed` for the
  first worked example). It is made with the kit identity `DrDad <drdad@local>`, as every scripted commit
  is. The commit `/change follow-up <name>` makes after it has written the `## Follow-up` lines has the
  subject `change <name>: follow-up` and the same identity.
- **Test seam:** everything `dad change-apply` does after the answer is ONE function in
  `change-apply.ps1`. A test case dot-sources the script and calls that function; the refusal case still
  covers the console check itself. No flag and no environment variable reaches the yes path.
- **Invariant(s):** (i) the apply is all or nothing - on any refusal or failure the design, the proposal
  and the folder are byte-identical to before; (ii) an id is never reused and never renumbered; (iii) a
  proposal never edits the design, and nothing but `dad change-apply` and `/design` changes a LOCKED one;
  (iv) the generated Impact block is rewritten whole on every `dad change-impact` run that finds the
  proposal valid and not stale - any other run writes nothing - and is never hand-edited; (v) the
  requirement count the ratchet sees never drops through an apply; (vi) an existing
  `docs/changes/<name>/` or archive folder is never overwritten.
- **Worked example.** (Every example line that is a requirement carries a `| ` gutter, which is NOT part of
  the file: without it the ratchet and every reader of this document would count the example's R2, R3 and
  R4 as requirements of the kit. The scripts of R50 and R51 must likewise never take a line inside a
  fenced code block for the start of an item.) The design holds, among its requirements:
  ```
  | - [x] R2: **Export.** The tool exports CSV.
  | - [x] R3: **Import.** The tool imports CSV.
  ```
  STORIES.md has `### Story S1: export a table   (R2)   <!-- Status: DONE closed:close-unit -->`; TASKS.md
  has an open task T2.1 with `- **Refs:** R3`. `docs/changes/export-json/proposal.md` after
  `dad change-impact export-json`:
  ```
  # Change: export-json
  Status: PROPOSED
  Design: docs/DESIGN.md
  Created: 2026-11-30

  ## Why
  Two users need JSON; importing moved to a separate tool.

  ## What changes

  ### MODIFIED R2
  Base: 157297728351
  | - [ ] R2: **Export.** The tool exports CSV and JSON.

  ### ADDED R4
  | - [ ] R4: **Encoding.** Every export is UTF-8 without a BOM.

  ### REMOVED R3
  Base: 919208939e85
  Reason: importing moved to a separate tool.
  Migration: use csv2db.

  ## Impact
  <!-- change-impact:begin - written by dad change-impact; do not edit -->
  Affected ids: R2 (modified), R3 (removed), R4 (added)
  Stories citing them: S1 (DONE) cites R2
  Tasks citing them: T2.1 (open) cites R3
  DONE work to review: S1
  No story covers: R4
  <!-- change-impact:end -->
  ```
  (`157297728351` is the hash of the one line `- [x] R2: **Export.** The tool exports CSV.`;
  `919208939e85` of `- [x] R3: **Import.** The tool imports CSV.`. In the Impact block `Affected ids`
  stands R2, R3, R4 - by id, not in the order of the operation headings R2, R4, R3; R4 is under
  `No story covers:` because no story heading cites it; and had no task cited an affected id, the third
  line would read `Tasks citing them: none`.) After the owner answers yes to
  `dad change-apply export-json` on 2026-12-01 the design holds:
  ```
  | - [ ] R2: **Export.** The tool exports CSV and JSON.
  |       Amended 2026-12-01 (human), change export-json.
  | - R3: REMOVED 2026-12-01 (human), change export-json: importing moved to a separate tool. Migration: use csv2db.
  | - [ ] R4: **Encoding.** Every export is UTF-8 without a BOM.
  |       Added 2026-12-01 (human), change export-json.
  ```
  its `Status:` line is LOCKED again and byte for byte the line it was before the apply, the folder is
  `docs/changes/archive/2026-12-01-export-json/` with `Status: APPLIED 2026-12-01 (human)` in its
  proposal, the index holds the amended design and not that proposal, and there is one new commit whose
  subject is `change export-json: R2 modified, R4 added, R3 removed` - the order of the proposal's
  operation headings - and whose author is `DrDad <drdad@local>`. The apply ends by printing
  `/change follow-up export-json` as the next step. S1 is DONE and on the "to review" list:
  `/change follow-up export-json` asks the owner "rework task, or no rework and why", the owner answers
  that S1 needs no rework and gives the reason, and the archived proposal then ends, after the Impact
  block's end marker, with:
  ```
  ## Follow-up
  - 2026-12-02 S1: no rework - S1 exports CSV, and the amended text still requires CSV.
  ```
  in one more commit, subject `change export-json: follow-up`, author `DrDad <drdad@local>`. Had the
  proposal's text for R2 carried a second line `Amended 2026-11-20 (human), change csv-quotes.` from an
  earlier change, the design after the apply would be the same five lines: that line is stripped and R2
  carries the one stamp of this change.
  Counter-example that
  MUST refuse: R2 was edited in the design after the proposal was written (its hash is no longer
  `157297728351`) - the apply prints which id is stale, changes nothing and exits non-zero. Run on that
  proposal, `dad change-impact export-json` keeps the line `Base: 157297728351`, names R2, writes nothing
  and exits 1.
  Second worked example, for CONTRACTS. (Here the `| ` gutter, which is NOT part of the file, is on every
  contract heading line and on every fence line of the example's own files: without it this document's
  readers would count the example's C1, C1a, C1b, C1c and C2 as contracts of the kit, and the example's
  fences would end the fence they are shown in.) The design holds, among its contracts, with no blank
  line between them:
  ```
  | ### C1: Export file
  - **Decision:** one file per table.
  | #### C1a: CSV dialect
  - **Decision:** comma, CRLF.
  | #### C1b: JSON shape
  - **Status: DECIDED 2026-11-20 (human).**
  - **Decision:** one array of objects.
  | ### C2: Import file
  - **Decision:** CSV only.
  ```
  `## What changes` of `docs/changes/json-lines/proposal.md` after `dad change-impact json-lines`:
  ```
  ### MODIFIED C1b
  Base: <12 hex digits>
  | ````
  | #### C1b: JSON shape
  - **Status: DECIDED 2026-11-20 (human).**
  - **Decision:** one object per line.
  - **Format:**
  |   ```
    {"id": 1}
  |   ```
  | ````

  ### ADDED C1c
  | ````
  | #### C1c: Line ending
  - **Decision:** LF.
  | ````

  ### REMOVED C2
  Base: <12 hex digits>
  Reason: importing moved to a separate tool.
  Migration: use csv2db.
  ```
  (The two `Base:` values are computed as in the first example and are not worked out here: for C1b over
  its three lines, from the `#### C1b:` heading to `- **Decision:** one array of objects.`; for C2 over
  its two lines; blank lines after either item would not be part of it and would not change its hash.
  Each fence is four backticks, as `/change` always writes, though C1c holds no fence and three would be
  valid there.) After the owner answers yes to `dad change-apply json-lines` on 2026-12-02 the design
  holds:
  ```
  | ### C1: Export file
  - **Decision:** one file per table.
  | #### C1a: CSV dialect
  - **Decision:** comma, CRLF.
  | #### C1b: JSON shape
  - Amended 2026-12-02 (human), change json-lines.
  - **Status: DECIDED 2026-11-20 (human).**
  - **Decision:** one object per line.
  - **Format:**
  |   ```
    {"id": 1}
  |   ```

  | #### C1c: Line ending
  - Added 2026-12-02 (human), change json-lines.
  - **Decision:** LF.

  | ### C2: Import file
  - REMOVED 2026-12-02 (human), change json-lines: importing moved to a separate tool. Migration: use csv2db.
  ```
  followed by exactly one blank line before whatever heading comes after C2. The one new commit has the
  subject `change json-lines: C1b modified, C1c added, C2 removed` and the author `DrDad <drdad@local>`.
  C1b carries its stamp directly under its own heading, above the Status bullet; C1c landed at the end of
  the C1 item, after C1b, its last sub-contract; one blank line now follows each of the three items the
  apply wrote or inserted, and none was added after C1a, which it did not touch; C2 kept its heading over
  one body line and is a tombstone
  from now on, so a later `### ADDED C2` or `### ADDED C2a` is invalid. Had the proposal held
  `### REMOVED C1` instead, with the same Reason and Migration, C1a and C1b would have gone with C1 and
  the one body line under the C1 heading would read
  `- REMOVED 2026-12-02 (human), change json-lines, with C1a, C1b: importing moved to a separate tool. Migration: use csv2db.`
  Counter-example that MUST fail: a
  proposal with both `### MODIFIED C1` and `### MODIFIED C1b` names a contract and one of its own
  sub-contracts - `dad change-impact` names C1 and C1b, writes nothing and exits 1.
- **Out of scope:** the Goal, security decisions, epics and solution architecture; merging two proposals
  into one; a partial MODIFIED; detecting two active proposals that touch the same id before either is
  applied (the second one's `Base:` goes stale at the first apply, which is the refusal that catches it).
````

## Impact
<!-- change-impact:begin - written by dad change-impact; do not edit -->
Affected ids: C7 (modified)
Stories citing them: none
Tasks citing them: T46.27 (DONE) cites C7, T46.28 (DONE) cites C7, T46.29 (DONE) cites C7, T63.2 (DONE) cites C7
DONE work to review: T46.27, T46.28, T46.29, T63.2
No story covers: none
<!-- change-impact:end -->
