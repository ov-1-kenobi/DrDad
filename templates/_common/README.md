# __PROJECT_NAME__

A project scaffolded with DrDad (design-first, agentic development). Replace this paragraph with one or two
sentences on what the project is for.

## Status

Start at `docs/STATUS.md` (done, next ready, blockers). The design contract is `docs/DESIGN.md` or
`docs/TEDD.md`; stories are in `docs/STORIES.md` and tasks in `docs/TASKS.md` once they exist.

## Build and test

The commands live in `CLAUDE.md` under "Build / test" (filled in by `/design` once the stack is chosen).
The CI workflow `.github/workflows/ci.yml` reads and runs those same commands, so a green check means the
project builds and its tests pass away from one developer machine. It fails until `/design` has filled them in.

## Working on it

Open the folder in Claude Code and follow `CLAUDE.md`. Never commit secrets: real values belong in
environment variables or a gitignored `.env` (commit `.env.example` with empty values).
