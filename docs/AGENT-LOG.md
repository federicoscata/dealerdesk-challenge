# Agent log

Every time an AI agent got something wrong on this project: what it said, how
it was caught, what changed, and how to stop it happening again.

## 1. "A trailing optional field makes rollback safe"

- **What it said:** during design, the agent proposed storing the fleet flag as
  a 6th field on customer records and claimed rollback to the old binary was
  safe because the old loader ignores extra fields.
- **How it was caught:** the human asked "so fleet is another type?". Looking
  at the data model again, the agent re-read `save_customers` in `dbfile.c`:
  it writes exactly five fields. After a rollback, the first save of the
  customer file would silently erase every fleet flag.
- **What changed:** fleet became a new customer type value `F`. Reading the
  code, the old binary should read it as retail and write it back unchanged
  (`%c`); the rollback test (plan Task 12) will prove it.
- **Prevention:** compatibility claims are proved through a full
  read -> save -> re-read cycle with real binaries (`make test-rollback`,
  plan Task 12).

## 2. "The sample data files are CRLF"

- **What it said:** while investigating, the agent reported that the `.dat`
  files used CRLF line endings and that the program rewrote them as LF.
- **How it was caught:** `git ls-files --eol` showed `i/lf w/crlf`: the
  repository stores LF; CRLF came from the Git for Windows default
  `core.autocrlf=true`.
- **What changed:** a `.gitattributes` forcing LF on checkout is planned
  (plan Task 2), so golden byte-for-byte comparisons will be the same on
  Windows, WSL and CI.
- **Prevention:** facts about repository content come from git, not from the
  working copy.

## 3. Wrong expected value in a planned test

- **What it said:** the implementation plan expected a salesman discount of
  307.11 for a fleet quote (list 15995.00, 2%).
- **How it was caught:** before execution, every expected value in the plan
  was recomputed with a script reproducing `calc_quote`: 2% of 15355.20 is
  307.104, which rounds to 307.10 (total 18292.72, not 18292.71).
- **What changed:** the plan's values were corrected; all others matched.
- **Prevention:** expected numbers come from the program or an executed
  calculation, cross-checked with real invoices; when a new test fails, the
  expected value is re-checked before the code.

## 4. Documentation stating planned work as done

- **What it said:** the first drafts of `AGENT-LOG.md` and `DECISIONS.md`
  described `.gitattributes`, the rollback test and other planned items in the
  present tense, cited the challenge-page port without inputs, and attributed
  the plate upper-casing promise to the README (it is in the Help screen).
- **How it was caught:** the `regression-checker` agent returned
  `UNVERIFIED` for each claim it could not prove from the repository; the
  `quality-reviewer` agent found the same tense problem plus a planned golden
  scenario (`quote-odd-customer-type`, with a type `F` customer) that the plan
  wrongly expected to stay unchanged once fleet pricing lands.
- **What changed:** tenses fixed with plan task references, sources corrected,
  the plan now declares that snapshot change in Tasks 9 and 10.
- **Prevention:** this is the review gate working as designed on its first
  run; it stays mandatory before every commit.

## Common root cause

All four were reasoning stated as fact without running anything (there was
no compiler yet at that point). The response is the rule "Verify, don't
infer" in `CLAUDE.md`, applied from now on, and a test for each case as the
plan lands them: `.gitattributes` with byte-exact golden tests (Tasks 2-4),
unit tests (Task 5), the rollback test (Task 12).
