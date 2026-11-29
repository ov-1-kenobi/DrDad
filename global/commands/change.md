---
description: CHANGE mode - change a LOCKED design through a proposal (docs/changes/<name>/proposal.md). Writes the proposal and nothing else; the owner applies it.
argument-hint: <summary of the change | follow-up <name>>
---
We are in **CHANGE mode** - a LOCKED design is changed through a PROPOSAL, not by editing it.

Change: **$ARGUMENTS**

**Be decisive - act, don't narrate.** Read what you need (Read/Grep/search) without asking.

## What this is for

A LOCKED design stays LOCKED. The proposal is a file that says what would change and why; the OWNER applies
it later with `dad change-apply`. This command edits NO file but the proposal: it does not edit DESIGN.md,
STORIES.md or TASKS.md, and it does not unlock anything. `/build` goes on while the proposal waits.

## 1. The name

Pick `<name>` from the summary: short, `lowercase kebab-case` (lower-case letters, digits and single
hyphens; it must match `^[a-z0-9]+(-[a-z0-9]+)*$`), `two to four words`. For example `export-json`.

State the name to the owner before anything is written: say "I will call this change <name>" first, and
only then create a file.

If the folder `docs/changes/<name>/` already exists, the command writes nothing and stops, and says so. An
existing proposal is never overwritten and never merged into; the owner picks another name or removes the
old folder.

## 2. The file

Write `docs/changes/<name>/proposal.md` - and only that file. Fill the skeleton below. `Design:` is the
path of the design document relative to the project (usually `docs/DESIGN.md`), `Created:` is today's date.
`## Why` is one to three sentences. Put the operations (section 3) where `<operations>` stands, one
level-3 heading per item. Leave the two marker lines exactly as they are: `dad change-impact` writes
between them.

Proposal skeleton:
```
# Change: <name>
Status: PROPOSED
Design: <design path>
Created: <YYYY-MM-DD>

## Why
<why>

## What changes

<operations>

## Impact
<!-- change-impact:begin - written by dad change-impact; do not edit -->
<!-- change-impact:end -->
```

## 3. The rules

A proposal changes the design through three operations on a stable id - a requirement `R<n>`, a contract
`C<n>` or a sub-contract `C<n><letter>`. Each is one level-3 heading under `## What changes`:

- `### MODIFIED <id>` - the item gets new text.
- `### ADDED <id>` - a new item.
- `### REMOVED <id>` - the item goes.

There is no RENAMED: a new title is a MODIFIED. A MODIFIED item carries the complete new text of the item,
never a diff, and that text begins with the item's own line (the requirement bullet or the contract
heading). For an ADDED item, suggest the next free id (the next number after the highest in the design;
any free id is valid). A REMOVED item carries two lines, `Reason:` and `Migration:` - why it no longer
holds, and what replaces it or what an existing project does. An ADDED item into a design that has no item
of its kind yet goes first in its section; the apply handles that, nothing to write for it.

Write no `Base:` line by hand: `dad change-impact` writes it.

A requirement's text is written unfenced, directly under its heading. A contract's text goes in ONE fence of
four backticks, with the contract's own heading line included as the first line inside the fence. A fence
closes on a line of at least as many backticks as it opened with, so no line inside the contract's text may
start with four or more backticks; a contract that shows a fence of its own inside uses three there.

The Goal, the security decisions, the epics and the solution architecture are out of a proposal's reach:
they are changed through `/design`, which unlocks the design, not through this command.

## 4. Then

Run `dad change-impact <name>` and relay what it reported to the owner: the ids affected, the stories and
tasks that cite them, the DONE work to review. If it exits 1, fix the proposal (it names the fault) and run
it again; do not tell the owner it is ready until it exits 0.

## 5. The end

Tell the owner to read the proposal and then to run `dad change-apply <name>` in a terminal, as the owner,
at a console. The apply is refused while anything under `docs/changes` is staged in git: commit or unstage
it first. This command NEVER runs `dad change-apply` itself: a model cannot approve its own change (R51),
and the apply asks for a person at a console for that reason.

This command hands nothing to a subagent itself (the follow-up below hands work to the /stories and /taskmap commands).

## 6. `/change follow-up <name>`

When the argument starts with the word `follow-up`, the rest is the name of a change the owner has already applied, and sections 1 to 5 do not run. This is the after-apply half: the line `dad change-apply` prints as its next step.

It works on the ARCHIVED proposal `docs/changes/archive/<YYYY-MM-DD>-<name>/proposal.md` and reads its Impact block, by path (that folder is not indexed). When there is no such folder, it stops and says the change was not applied; it writes nothing.

Every ADDED id, the lines that read `No story covers:`, gets a story: hand the ADDED ids to `/stories`.

For EACH DONE story under `DONE work to review`, ask the owner the question "rework task, or no rework and why", one story at a time, and wait for the answer before the next story.

A rework becomes a task through `/taskmap`: a task of THAT story whose `Refs:` line contains `change <name>`.

For a "no rework", write one line in the archived proposal, AFTER the Impact block's end marker, under the heading `## Follow-up` (add the heading once, never twice): `- <YYYY-MM-DD> S<n>: no rework - <why>`, for example `- 2026-12-02 S1: no rework - S1 exports CSV, and the amended text still requires CSV.`

The reason after `no rework -` is the owner's own words; it is never the command's own, and when the owner gives no reason the command writes no line for that story.

Then make ONE commit, with the subject `change <name>: follow-up`, run as `git -c user.name="DrDad" -c user.email="drdad@local" commit ...` so that the author is `DrDad <drdad@local>`.

Until every DONE story is decided and every ADDED id has a story, `dad doc-stats -Findings` shows a `[change]` line for the change; the owner may also add a `## Follow-up` line by hand.
