# NOTES

## What I changed, and why in this order

The problem in the brief is not missing features: nobody dares to change the
code. So I put a safety net in place before touching any behaviour, and only
then shipped the ticket through it.

1. **Rules first** (`CLAUDE.md`, `docs/DECISIONS.md`). The README, the Help
   screen and the code disagree (trade 5% vs 10%, VAT base, PIN, data path).
   Git history shows the code was changed on purpose (`8ffd2ad`, `9dc21bb`,
   `a42d118`) and real invoices match it, so **the code is the specification**.
2. **A reproducible build** (`Makefile`, C89 so the Borland PC keeps working,
   LF line endings forced by `.gitattributes`).
3. **Golden-master tests recorded from the original program**: 50+ scripted
   sessions whose screens and data files must match byte for byte. They pinned
   today's behaviour, including its oddities (`-0.00`, the 15% cap, lower-case
   plates), before anything changed.
4. **Unit tests** for `calc_quote`, with expected values taken from the real
   invoices, never from mental arithmetic.
5. **CI** (gcc, clang, ASan/UBSan, a 32-bit Windows binary, the rollback test).
6. **One real bug fixed**: `strtok` skips empty fields, so a trade customer
   saved without an email reloaded as retail and a vehicle without a make
   reloaded with price 0. It was shown first as a known-failure test, then
   fixed. Other oddities were documented, not changed: staff must not notice
   anything but the feature.
7. **TICKET-142** on a branch, merged through a pull request with CI green.
8. **Release on tag**, README corrected in place ("Documentation corrected in
   2.4" notes), `CHANGELOG.md` with a note for the showrooms.

The toolchain is deliberately small: gcc, make and bash, which the team already
has. Three tools for a 1,000-line program would not have been adopted.

## The feature

- Fleet is a **third customer type `F`**, not a new field: the old binary reads
  `F` as retail and writes it back unchanged, so a rollback is safe.
- Trade and fleet are **exclusive**; 4% is taken from the list price and the
  salesman discount applies to what remains, as after the trade discount.
- Existing customers are switched with a menu entry that **mirrors Stock ->
  Reserve / release**, a gesture staff already know.
- Invoices **store** the fleet amount (optional 12th field, written only when
  above zero), so old invoices never gain a fleet line.
- Non-fleet output is unchanged to the byte: all earlier golden scenarios pass,
  and old and new `calc_quote` are bit-identical on 492,919,056 inputs for every
  type except `F`.
- `make test-rollback` builds the original program from git and runs it on data
  written by v2.4: customer types and amounts survive its save.

## How I worked with the agent

I used Claude Code. The setup I worked with is in the repo: `CLAUDE.md` (rules
and workflow) and two review agents in `.claude/agents/`. At the end I turned
what I had done by hand into helpers for whoever works on the repo next: a
`/ship-change` command for the commit gate, a `golden-scenario` skill (a fresh
agent added two scenarios using only it; its gaps were fixed), and
`AGENTS.md` / `.github/copilot-instructions.md` for other tools.

- **Decisions stayed with me.** The agent proposed options with a
  recommendation; I chose, one decision at a time. Each decision is a row in
  `docs/DECISIONS.md`.
- **A gate before every commit**: build with `-Werror`, all tests, then a
  `quality-reviewer` and a `regression-checker` agent in parallel. The second
  re-runs the old and new binaries and marks any claim in the commit message it
  cannot prove as `UNVERIFIED`. I read the diff and the findings and approved
  or rejected each one.
- **Small commits, each green**, with the reason in the message.

**Where it went wrong, and how it was caught** (all in `docs/AGENT-LOG.md`):

- **Caught by me.** The agent first stored the fleet flag as a 6th customer
  field and said rollback was safe because the old program ignores extra
  fields. I asked "so fleet is another type?". Re-reading `save_customers`
  showed the old program writes five fields back, so the first save after a
  rollback would erase every fleet flag. We switched to type `F`; the rollback
  test now fails if anyone goes back to the 6th-field design.
- **Caught by the review agents.** Expected values computed in its head
  (307.11 instead of 307.10), docs describing planned work as done, two
  scenario names that were one directory on Windows, and two parallel agents
  running `make clean` in the same folder.
- **The common cause** was stating reasoning as fact without running anything.
  The rule "Verify, don't infer" in `CLAUDE.md` came out of that.

## Assumptions

- The code is right where it disagrees with the docs; prices do not change.
- A fleet customer buys to use and a trade customer to resell, so they are
  exclusive (consistent with the UK Supply of New Cars Order 2000).
- The 4% replaces the fleet discount staff typed by hand. The CHANGELOG tells
  the showrooms to stop doing that; there is no in-app warning.
- On invoices the trade discount stays merged in "Discounts", as today.
- Tests are exact against our gcc build. Production Windows binaries come from
  Borland (32-bit, x87); I cannot run it, so half-penny cases are unproven there.
- After a rollback the old program still corrupts records with empty fields,
  as it always did.

## Next steps with more time

- Validate the mingw Windows binary against the Borland build (golden tests on
  Windows), then retire the build PC.
- Business decisions on documented oddities: case-sensitive plate search, the
  out-of-date Help screen, a 15% discount with no approval, the trade discount
  changed in a commit titled "fix", selling reserved vehicles.
- Robustness: atomic saves, record limits that truncate silently, a missing
  `next_ids.dat` that duplicates IDs.
- An in-app hint when a discount is typed for a fleet customer; an Edit customer
  screen.
- CI runs on pushes to `main` and on pull requests, not on every branch push
  (one early commit title says otherwise).
