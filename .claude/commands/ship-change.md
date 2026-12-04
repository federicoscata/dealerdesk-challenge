---
description: Take the current DealerDesk change through the review gate and prepare its commit
argument-hint: "[what this change is meant to do]"
---

Take the uncommitted change in this repository through steps 3-7 of the
workflow in `CLAUDE.md`, then prepare its commit. The change itself was
proposed and approved before (steps 1-2). Intended change, as the developer
describes it: $ARGUMENTS

1. **Scope.** Run `git status` and `git diff --stat`. If the change mixes
   unrelated things, propose how to split it into separate commits and stop
   for the developer's answer. If no intended change was given above, ask
   for it: the regression check needs it.

2. **Tests.** Run, from the repository root:

       make clean && make WERROR=1 test && make test-rollback

   If anything fails, stop and report the failure. Do not edit expected
   snapshots to make a test pass. If a new test fails, re-check its expected
   value before the code.

3. **Draft the commit message** in the house format:

       <area>: <imperative summary, at most ~70 characters>

       Why: <reason>
       Unchanged: <what stays identical, when relevant>
       Verified: <commands and results, agent verdicts>

   If files under `tests/golden/*/expected/` changed, name each one and say
   why. No `Co-Authored-By` lines.

4. **Review.** Launch the `quality-reviewer` and `regression-checker` agents
   in parallel. Give both the diff range (`git diff HEAD`), the intended
   change and the draft message. They work on isolated copies, never in
   this directory.

5. **Report to the developer**: the diff summary, the test results, each
   finding of each agent with your recommendation (fix / leave, and why),
   and the draft message. Then stop. The developer approves or rejects each
   finding and the commit.

6. **After approval only**: apply the approved fixes. If they changed code
   or tests, run steps 2-5 again on the new diff. Then stage the files one
   by one (never `git add -A`), commit, and push following the branch and
   push rules in `CLAUDE.md`. Tags only on explicit request.
