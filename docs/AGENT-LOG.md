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

## 5. Two scenarios that were one on Windows

- **What it said:** the agent generated golden scenarios `sale-confirm-y` and
  `sale-confirm-Y` and reported 53 scenarios recorded.
- **How it was caught:** the `quality-reviewer` agent counted 52 and found
  `sale-confirm-y` missing: on NTFS the two names are the same directory, so
  the second overwrote the first. The `regression-checker` agent found a
  second portability problem in the same round: an empty `expected/data/`
  directory that git does not track, so the scenario would fail after a
  clone.
- **What changed:** scenarios renamed `sale-confirm-lower-y`,
  `sale-confirm-upper-Y`, `sale-confirm-upper-Yes`; the runner only creates
  `actual/data/` when the program leaves a `data/` directory.
- **Prevention:** scenario names differ by more than letter case; review the
  count of recorded scenarios against the list.

## 6. A predicted difference that did not happen

- **What it said:** during investigation the agent predicted that a price
  entered with three decimals (10495.555) gives a different quote total
  before and after a restart, because the file keeps two decimals.
- **How it was caught:** the recorded golden scenario shows 12829.67 both
  times: for this value the rounding falls on the same side.
- **What changed:** the scenario stays, documenting the real behaviour; the
  claim was not repeated in any document.
- **Prevention:** the same rule as above: predictions are checked by running
  them before they are written down as facts.

## 7. Two review agents in one working tree

- **What happened:** the `quality-reviewer` and `regression-checker` agents
  ran in parallel in the same working tree; one ran `make clean` while the
  other was running the golden tests, which then failed with "exited with
  status 127" (binary missing).
- **How it was caught:** the `regression-checker` agent noticed the
  impossible failures and redid its checks on an isolated copy in `/tmp`.
- **What changed:** both agent definitions now require working on an
  isolated copy and never building or cleaning inside the repository.
- **It happened again in a different way** (plan Task 6): a review agent
  passed `cd "$tmp"` through `wsl -- bash -c "..."`; the outer shell expanded
  `$tmp` to nothing and `make clean` ran in the repository. No tracked file
  changed. The agent definitions now require running commands from a script
  file inside the copy.
- **Prevention:** parallel agents never share a working directory.

## 8. Mental arithmetic again, caught before running

- **What it said:** a new fleet unit test (plan Task 9) expected a retail
  total of 12828.00 for list 10495.00.
- **How it was caught:** the "Verify, don't infer" rule: before running the
  test, the value was recomputed with a script reproducing `calc_quote`:
  12829.00.
- **What changed:** the expected value, before the test ever ran.
- **Prevention:** the rule worked as intended; it stays.

## 9. A rollback guarantee stated without its exception

- **What it said:** the docs said customer types survive the original
  binary saving the data.
- **How it was caught:** the final whole-branch review (fresh reviewer)
  ran the original binary on a fleet customer with an empty email: its
  loader shifts the fields and the type is lost.
- **What changed:** the exception is documented (DECISIONS, design 7.1)
  and pinned by a check in `make test-rollback`.
- **Prevention:** rollback fixtures include records with empty fields.

## 10. "The same four sources as always"

- **What it said:** the rewritten README described the build as using "the
  same four sources as always".
- **How it was caught:** the review agent checked every factual sentence of
  the new docs against git: in 2014 the sources were main.c, dbfile.c,
  screen.c and report.c; calc.c arrived in 2015.
- **What changed:** the README names the sources instead.
- **Prevention:** documentation gets the same claim-by-claim check as code.

## Common root cause

Entries 1-4 and 6 were reasoning stated as fact without running anything
(there was no compiler yet for 1-4); entry 5 was a platform assumption. The response is the rule "Verify, don't
infer" in `CLAUDE.md`, applied from now on, and a test for each case as the
plan lands them: `.gitattributes` with byte-exact golden tests (Tasks 2-4),
unit tests (Task 5), the rollback test (Task 12).
