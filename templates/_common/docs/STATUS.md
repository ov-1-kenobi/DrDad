# Status - <project>
<!-- The project DASHBOARD - a compact "where are we" so any session/agent can orient in one read.
     DERIVED, not authoritative: the sections below the Snapshot are composed by the librarian-agent from
     TASKS.md / STORIES.md / grades/ (those sources win on any conflict) and written into this file by
     the orchestrator. The one original section is "Issues & blockers". Keep the whole file under ~60
     lines. Indexed - reindex after updating.
     The Snapshot section just below is GENERATED: close-unit rewrites it on every close (doc-stats -UpdateStatus),
     so its counts are always current. The sections below it are prose and only as fresh as the last
     /audit status - the Snapshot says how many units have closed since. -->

## Snapshot
- As of: <YYYY-MM-DD>  (session model: <model>)
- DESIGN: <DRAFT | LOCKED>   Stories: <done>/<total>   Tasks: <done>/<total>

## Done (recent, newest first)
- <Txx (Sx)> <one-line what landed>  (grade <A-F>)

## In progress / next ready
- NEXT: <the next unchecked task whose deps are all [x], one line>
- <anything mid-flight and its state>

## Issues & blockers (dated; clear them when resolved)
- <YYYY-MM-DD> <issue - what is stuck, why, what unblocks it>

## Notes for the next session
- <the one or two things worth knowing before picking the work back up>
