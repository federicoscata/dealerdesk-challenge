# DealerDesk — instructions for AI agents

## What this is

DealerDesk is a menu-driven terminal application in C (about 1,000 lines) that
car dealership staff use every day for stock, customers, quotes and invoices.
Data lives in pipe-separated text files under `./data`. It has been in
production for years; staff rely on it behaving exactly as it does today.

Approved design: `docs/superpowers/specs/2026-12-04-dealerdesk-design.md`.
Implementation plan: `docs/superpowers/plans/2026-12-04-dealerdesk.md`.

## Build and test

Run from the repository root (Linux, macOS or WSL):

    make                  build ./dealerdesk
    make test             unit tests + golden-master tests
    make WERROR=1 test    the same, warnings as errors (what CI runs)

The build does not track compiler or flags: after changing CC, WERROR or
CFLAGS_EXTRA, run `make clean` first.
    make golden-update    re-record golden snapshots (only on purpose)
    make test-rollback    prove the original binary still reads and keeps new data
    make rollback-update  re-record the rollback snapshots (only on purpose)

Never edit files under `tests/golden/*/expected/` by hand, except the wrong
lines of a new `KNOWN_FAILURE` scenario (see the golden-scenario skill).
Re-record a scenario with `bash tests/golden/run.sh --update <name>` and
review the diff; `make golden-update` re-records all of them.

## Rules

1. **The code is the specification, not the README.** README, Help screen and
   code disagree in several places; the code wins. Git history shows the code
   was changed on purpose. Record every disagreement in `docs/DECISIONS.md`.
2. **Data files stay compatible in both directions.** Only additions today's
   binary already tolerates. Rollback means restoring the old binary, so data
   written by a new version must be readable by the old one, and amounts and
   customer types must survive the old one saving it. Accepted exception: the
   fleet breakdown stored in the optional 12th invoice field may be lost if
   the old binary saves invoices (amounts and totals stay correct).
3. **Non-fleet quotes, invoices and data files must not change by a single
   byte.** The only accepted exception is the version number in the screen
   header.
4. **Do not fix visible behaviour that is not in the ticket.** Odd behaviours
   found in the code are documented (design §6), not changed, unless they
   corrupt data.
5. **C89 only** for new or changed C code: `/* */` comments, declarations at
   the start of a block, no `snprintf`, no C99 headers. Production Windows
   builds still use an old Borland compiler.
6. **English only** in everything committed.
7. **No `Co-Authored-By` trailers.** AI use is declared in `NOTES.md` and the agent files.

## Verify, don't infer

Every claim about code, data or numbers that goes into a commit message,
`docs/DECISIONS.md` or `NOTES.md` cites the command or test that proves it.

- Format and compatibility claims are proved in both directions and through a
  full read -> save -> re-read cycle with the real binaries.
- Facts about repository content come from git (`git ls-files --eol`,
  `git show <commit>:<file>`), not from the working copy.
- Expected numbers in tests come from the original program or from an executed
  calculation, cross-checked with real invoices. Never mental arithmetic.
- When a new test fails, re-check the expected value before touching the code.

## Workflow for every change

1. Propose the change and why; the human approves.
2. Implement it in small steps (one logical change per commit).
3. `make clean && make WERROR=1 test && make test-rollback` must be green. Bugs are shown first with a golden
   scenario marked `KNOWN_FAILURE` (the suite stays green), then fixed in the
   next commit, which removes the marker.
4. Run the `quality-reviewer` and `regression-checker` agents in parallel on
   the diff, giving the regression checker the list of intended changes.
5. Show the human the diff and both reports; commit only after approval.
6. Commit message:

       <area>: <imperative summary>

       Why: <reason>
       Unchanged: <what stays identical, when relevant>
       Verified: <commands/tests run, agent verdicts>

   Golden snapshots change only when the message says which and why.
7. Push to `origin`. Part 1 goes to `main`; TICKET-142 goes through branch
   `ticket-142` and a pull request in this repository. Tags only with explicit
   approval.

## Helpers

- `/ship-change [intended change]` (`.claude/commands/ship-change.md`) runs
  steps 3-7 of the workflow above and drafts the commit.
- The `golden-scenario` skill (`.claude/skills/golden-scenario/SKILL.md`)
  explains how to add, record and check a golden scenario.
- `AGENTS.md` and `.github/copilot-instructions.md` point other tools here.

## Where decisions go

- `docs/DECISIONS.md` — one row per decision: date, decision, alternatives,
  why. Written when the decision is made.
- `docs/AGENT-LOG.md` — every time an agent got something wrong: what it said,
  how it was caught, what changed, how to prevent it.
