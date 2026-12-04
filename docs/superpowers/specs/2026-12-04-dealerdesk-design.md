# DealerDesk: safer delivery + TICKET-142 fleet discount — design

Date: 2026-12-04
Status: approved 2026-12-04

## 1. Intent

DealerDesk is a ~1,000-line C terminal app used daily by car dealership staff
(stock, customers, quotes, invoices). It works, but every change is slow and
nervous: no tests, no CI, no reliable build, documentation nobody trusts, manual
releases (`RELEASE.txt`: copy the binary to a file share, rename the old one to
roll back).

The work has two parts, in this order:

1. **Make changes safe to deliver**: a reproducible build, tests that pin down
   today's behaviour to the penny, CI, a repeatable release, and an AI-agent
   setup that the team can reuse on this codebase.
2. **Ship TICKET-142 (fleet discount) through that pipeline**, proving the
   pipeline works on a real change.

This is also a take-home exercise: reviewers read the commit history, the agent
setup and `NOTES.md`, and they judge the reasoning behind priorities more than
completeness. Every commit must be explainable on its own and say *why*.

## 2. Goals, non-goals, anti-goals

**Goals**
- `make`, `make test` work on Linux/WSL with only gcc (or clang), make and bash.
- Characterisation ("golden master") tests capture the current behaviour of
  every screen and data file write, before any product code changes.
- Unit tests document the pricing rules in `calc.c`.
- GitHub Actions runs build + tests on every push; a version tag produces a
  release with binaries attached.
- TICKET-142 delivered with its acceptance criteria demonstrated by tests.
- Repository-level agent setup (instructions, two review agents) committed and
  actually used on every step.

**Non-goals**
- Refactoring for its own sake, restructuring `main.c`, changing the storage
  format, replacing the menu UI.
- Fixing behaviours that look odd but are what production does today (see §6).

**Anti-goals (a failure even if everything "works")**
- Any change a non-fleet customer's quote or invoice would show, even one
  character, other than the version number (§7.6).
- Any data file change that today's binary could not read, or that today's
  binary would silently damage on save (rollback must stay safe).
- A toolchain heavier than the codebase; tools the team would not adopt.

## 3. Constraints

- **The code is the specification, not the README.** README, Help screen and
  code disagree (trade discount 5% vs 10%, VAT base, delivery VAT, manager PIN,
  plate upper-casing, `report.c`, data path, version). Git history shows the
  code was changed deliberately (e.g. `9dc21bb` VAT on discounted price per the
  accountant, `3a46905` delivery is vatable, `8ffd2ad` trade 5%→10%) and
  existing invoices match the code (invoice 50231: 10% of 13495 = 1349.50). The
  browser port on the challenge page also matches the code. Where they
  disagree, the code wins.
- **Data files stay compatible both ways.** Only additions the current binary
  already tolerates. The release process rolls back by restoring the old
  binary, so data written by the new version must be readable — and survive a
  save — by the old one, where money is involved.
- **Staff must not notice anything except the feature** (brief). Bugs that
  would change visible behaviour are documented, not fixed, unless they
  corrupt data (§6).
- Production Windows builds are made with Borland on an old PC (32-bit, x87
  FPU). We cannot run that compiler; golden outputs are exact against our gcc
  build of the original code. Half-penny cases could theoretically round
  differently on x87. Stated as an assumption in `NOTES.md`.
- Everything in the repository is in English.
- No `Co-Authored-By` trailers; AI use is declared in `NOTES.md` and the agent
  files.

- **Compiler compatibility (builder's call).** Who builds the production
  binary from 2.4 is not ours to decide. New code stays C89 (no `//`
  comments, declarations at block start, no `snprintf`/C99 headers) so the
  Borland build keeps working; every build (local and CI) uses `-std=c89 -pedantic`. The mingw
  Windows binary is a candidate replacement, not yet validated against
  Borland output (msvcrt `printf` may round half-pennies or print `-0.00`
  differently): moving production to it is a next step that needs the golden
  tests run on Windows.

## 4. Approaches considered (build/test/CI)

1. **C + shell, no dependencies — chosen.** Makefile; unit tests as a small C
   file with a couple of assertion macros; golden tests as a bash script that
   runs the binary on a copy of the data and diffs screen output and `.dat`
   files against committed snapshots; GitHub Actions with gcc, clang,
   sanitizers and a mingw Windows binary; release on tag.
   *Why:* the team's problem is lack of confidence, not lack of tooling. The
   smallest toolchain that gives real confidence is the one the team will
   adopt: everything runs with gcc, make and bash.
2. CMake + CTest + Unity/cmocka + bats. Standard and scalable, but three or
   four new tools for a program that builds with one gcc command.
3. Python/pytest for everything (subprocess for golden, ctypes for `calc`).
   Pleasant for golden tests, but forces Python on a C team and makes unit
   testing C awkward.

## 5. Agent setup (committed to the repo)

- `CLAUDE.md`: what DealerDesk is, how to build/test, the rules in §3, the
  workflow below, and "never edit `tests/golden/*/expected` by hand — use
  `make golden-update` and review the diff".
- `.claude/agents/quality-reviewer.md`: C-specific review of a diff —
  readability, buffer and string safety (`strncpy`, `strtok`, `sscanf`,
  `fgets` sizes), I/O error handling, consistency with existing style (C89-ish,
  4-space indent, `static` helpers). Read-only, one finding per line with
  severity and proposed fix.
- `.claude/agents/regression-checker.md`: given the diff and the list of
  intended changes, proves everything else is unchanged — runs `make test`,
  inspects any golden snapshot diff, checks old-file → new-binary and
  new-file → old-binary compatibility for touched formats. Read-only.
- `docs/DECISIONS.md`: one entry per decision (date, decision, alternatives,
  reason), written when the decision is made.
- `docs/AGENT-LOG.md`: every time the agent got something wrong and how it was
  caught. Entries so far: (1) the agent claimed a trailing optional customer
  field made rollback safe; the user questioned the data model; re-checking
  `save_customers` showed the old binary drops a 6th field on save; switched
  to a new type value `'F'`. (2) The agent reported the sample `.dat` files as
  CRLF; `git ls-files --eol` showed the repository stores LF and CRLF came
  from the Git for Windows default `core.autocrlf=true`. (3) A planned test
  expected 307.11; recomputing with a script gave 307.10.

**Workflow per step** (written in `CLAUDE.md`): propose the change and why →
human approves → implement → `make` with `-Werror` and `make test` green →
run both review agents in parallel → human reviews diff and findings → one
commit per step, message explains why.

## 6. Pre-existing defects found (investigated in code and history)

**Fix (data corruption, and the feature builds on it):**
- **Empty fields shift on reload.** `dbfile.c` parses with `strtok`, which
  treats `||` as one separator. `add_customer` allows empty phone/email and
  `add_vehicle` allows empty make/model; `save_*` writes them as empty fields;
  nothing else normalises them. After a restart, `2009|Name|tel||T` loads as
  email `"T"`, type `'R'` (trade customer silently loses 10%). A vehicle with
  empty make loads with price 0. The next save of that file makes the
  corruption permanent. No empty fields exist in the sample data. Fix: replace
  `strtok` with a C89 helper `next_field(char **cur)` that splits on `|`,
  returns `""` for an empty field and `NULL` when the line has no more fields
  (so missing trailing fields keep today's defaults). Lines without empty
  fields load exactly as before; the save format is untouched. Proved with a
  known-failure test committed first (§12).

**Document only (visible behaviour, business decision) — in `NOTES.md` next steps:**
- Plate search is case-sensitive (`strcmp`) while `76169d5` stopped upper-casing
  plates on entry; data contains `yf20 hbn`, `ma17 zzt`, `hn69 aab`; Help says
  plates are upper-cased. Proposed fix: case-insensitive lookup only.
- Help screen wrong in three places (5% trade, manager PIN, upper-case plates).
  Not changed, and no fleet line added to Help (a correct 4% next to a wrong 5%
  would be inconsistent).
- Trade discount went 5%→10% in a commit titled "fix" with no explanation;
  15% salesman cap with no approval since the PIN was removed (`a42d118`).
- Non-numeric menu input reads as 0 (exits from the main menu); negative
  trade-in accepted; reserved vehicles can be sold to anyone; missing
  `next_ids.dat` restarts counters and duplicates IDs; loading stops silently
  at 500/500/2000 records and the next save truncates; saves are not atomic;
  `net`/`total` are not rounded (they match today; golden tests pin them);
  `view_invoice` prints `-0.00` when there is no discount.

## 7. TICKET-142 design

### 7.1 Data model
- Customer `type` gains a third value: `R` retail, `T` trade, **`F` fleet**.
  No new field. Example: `2008|Greenway Taxis|...|F`.
- Why not a 6th field: today's binary reads extra trailing fields but writes
  back only five, so after a rollback the first customer save would silently
  erase every fleet flag. A type value `'F'` (read in the code; proved by the rollback test) is read by today's binary as
  "not trade" (retail pricing, no crash) and written back unchanged (`%c`).
  Exception (found in the final review): a customer with an empty phone or
  email is still corrupted by the original binary's save, as before this
  work, because its loader shifts the fields; the type is lost then.
- Trade and fleet are **mutually exclusive by construction**. Trade customers
  buy to resell; fleet customers buy to use (consistent with the UK Supply of
  New Cars Order 2000 definition of fleet customer, which excludes dealers).
  Stacking (14%) would be a business decision.

### 7.2 Pricing (`calc.c`)
- `QUOTE` gains `fleet_disc`.
- `if (type == 'T') trade_disc = rnd2(list * 0.10); else if (type == 'F') fleet_disc = rnd2(list * 0.04);`
  — an exclusive chain, never two independent `if`s.
- Salesman discount is computed on `list - trade_disc - fleet_disc` (same as
  trade today); cap stays 15%.
- `net = list - trade_disc - fleet_disc - disc`; everything after is unchanged
  (delivery 150.00, VAT 20% on net + delivery, registration 55.00, trade-in).
- Fees are never discounted.
- Example (Greenway, list 10495.00, salesman 2%): fleet 419.80, salesman 201.50,
  net 9873.70, VAT 2004.74, total 12083.44.
- Unit tests: `T` → fleet 0; `F` → trade 0; `R` and odd values (`t`, `f`, `X`)
  → both 0; non-fleet results identical to the original function.

### 7.3 Screens
- **Quote** (`print_quote`): `Fleet discount` line in the same position and
  format as `Trade discount`, shown when `fleet_disc > 0`. Customer header shows
  `(Fleet)` for type `F`; `(Retail)`/`(Trade)` unchanged.
- **Customer list** TYPE column: `Fleet` for `F`.
- **Add customer**: after `Trade customer (Y/N)?`, if the answer is N, ask
  `Fleet customer (Y/N)?`.
- **Customers menu**: new `4. Fleet / retail customer` before `0. Back`.
  Mirrors Stock → `6. Reserve / release vehicle` (a toggle staff already
  know): `Customer ID : `, `Customer not found.`, `Customer is a trade
  customer.`, `Customer 2008 is now FLEET.` / `... is now RETAIL.`. An explicit
  Y/N variant was considered and rejected for consistency with the known
  gesture; the final state is always printed. Toggle rule: `T` refused;
  `F` becomes `R`; anything else (including odd values read from a file)
  becomes `F` (builder's call).
- **Help screen**: unchanged.

### 7.4 Invoices
- `INVOICE` gains `fleet`, stored as an optional **12th field**. `disc` keeps
  its meaning: all discounts together (now including fleet).
- View: `Discounts` shows `disc - fleet`; a `Fleet discount` line follows,
  only when `fleet > 0`.
- The 12th field is written **only when `fleet > 0`**, so invoice lines of
  non-fleet sales stay byte-identical to what the original binary writes
  (builder's call).
- Old invoices (11 fields) load with `fleet = 0` and display byte-for-byte as
  today (including `-0.00`). A fleet line is never derived from the
  customer's current type (that would wrongly decorate invoice 50232).
- Rollback: today's binary shows the invoice with `Discounts` = all discounts
  and correct totals; if it saves invoices the 12th field is lost — the
  breakdown is lost, never the amounts. Accepted and documented.
- On invoices the trade discount stays merged in `Discounts`, as today: giving
  it its own line would change trade customers' invoices.
- Invoices written by our code always satisfy `fleet <= disc`; no extra
  validation for hand-edited files.

### 7.5 Operational note
Staff currently enter the fleet discount by hand in the Discount field (e.g.
invoice 50232, 8%). After release they must stop, or fleet customers get it
twice. Handled through the visible quote line and the release notes
(`CHANGELOG.md`: "Fleet discount is now automatic: do not enter it in the
Discount field"). No in-app warning (unrequested visible change; next steps).
Assumption: the 4% replaces the manual fleet discount; negotiated discount
remains separate.

### 7.6 Version
Bump to **v2.4**, defined in one place. Golden snapshots change only in the
header line, in a dedicated commit. README and `RELEASE.txt` aligned.

## 8. Tests

- `tests/test_calc.c`: pricing rules, including the three sample invoices
  recomputed and the fleet cases in §7.2.
- `tests/golden/<scenario>/`: `input.txt` (keystrokes), optional `data/`
  override, `expected/screen.txt`, `expected/data/*.dat`. The runner copies
  data to a temp dir, runs the binary there with the input and diffs. No
  normalisation is needed: output contains no paths, and the date is fixed by
  the hook below (builder's call).
- A fixed date for tests: the binary reads `DEALERDESK_TODAY` (YYYY-MM-DD) only
  if set; production never sets it.
- Golden snapshots are recorded from the **original** code first, so every
  later commit is measured against untouched behaviour.
- Scenarios (minimum): quote retail/trade with discounts 0, negative, 15,
  15.01, 100, 12.345 (shown 12.3%), a half-penny case (7.5% of 9295), tiny
  discount; trade-in 0/positive/negative/larger than total/3 decimals; price
  with 3 decimals before and after restart; price typed with a comma;
  odd/missing customer type; sale confirmed y/Y/Yes and cancelled N; sale of
  reserved/sold/unknown vehicle and unknown customer; invoice with no
  discount (`-0.00`); the three existing invoices; unknown customer/vehicle on
  an invoice; load+save round trip; comment/blank lines dropped on save; empty
  fields (fails until the fix); missing data dir/files; missing
  `next_ids.dat`; over-limit file; long input; `|` in input; non-numeric menu
  input; invalid option; EOF mid-flow; list truncation; empty name search;
  duplicate plate; reserve/release; rejected inserts not consuming IDs.
- **Rollback test:** the original binary (built from base commit `a2ba708` in CI)
  is run against data files produced by the new version (fleet customer,
  invoice with 12th field) and must load, quote and save without damaging
  the `F` type.
- Fleet scenarios: quote and sale for a fleet customer, add fleet customer,
  toggle R→F→R, toggle refused for trade, old invoice 50232 unchanged after
  Greenway becomes fleet.

## 9. CI and release

- `.github/workflows/ci.yml` on push/PR: matrix gcc + clang on ubuntu,
  `make test`; one job with `-fsanitize=address,undefined`; a mingw-w64
  cross-compiled Windows binary as an artifact; the rollback test.
- `.github/workflows/release.yml` on tag `v*`: build, test, attach Linux and
  Windows binaries and the CHANGELOG section to a GitHub release.
- `.gitattributes` with `* text=auto eol=lf`: the repository stores LF, but a
  Windows checkout with `core.autocrlf=true` turns text files into CRLF, which
  would make byte-for-byte golden comparisons differ between Windows/WSL and
  CI. Forcing LF on checkout makes them identical everywhere.

## 10. Documentation

- `README.md` corrected to describe the code, with a `> [!NOTE]` at each
  corrected point ("Documentation corrected in 2.4. Earlier versions said …
  Pricing has not changed."), after the golden tests exist.
- `CHANGELOG.md` (Keep a Changelog): 2.4 — Added fleet discount; Fixed empty
  fields shifting on reload; Fixed README pricing rules.
- `RELEASE.txt` replaced by the tag-based process (old manual steps kept as
  fallback).
- `NOTES.md` (≤ 2 pages): what and why, how the agent was used (with the
  AGENT-LOG entries), assumptions, next steps.

## 11. Commits, branches, push

- **Small commits:** one logical change each, explainable in one sentence.
- **Every commit is green:** builds with `-Werror`, `make test` passes, so the
  history can be walked and bisected.
- **Bugs are shown before they are fixed, without red commits:** first a test
  marked *known failure* (reported, but the suite stays green), then the fix
  that removes the mark.
- **Golden snapshots change only when the commit says so** in its message
  (e.g. "golden: only the header line changes, v2.3 -> v2.4"). Any other
  snapshot change is a regression.
- **Message format:** `<area>: <imperative summary>` then `Why:`,
  `Unchanged:` (when relevant), `Verified:` lines. No `Co-Authored-By`.
- **Before every commit:** build, tests, both review agents in parallel, then
  the human reviews the diff and findings and approves.
- **Branches:** part 1 (pipeline) goes straight to `main`. TICKET-142 is built
  on branch `ticket-142` and merged through a pull request **in our own
  repository** (the challenge page forbids only pull requests against the original repository), with CI
  green, using a merge commit so the individual commits stay visible.
- **Push:** to `origin` after each approved commit. Tag `v2.4` (which creates
  the GitHub release) only at the very end, after explicit approval.
- **Scope:** the whole design is in scope; no time-based cuts.

## 12. Order of work (one commit or a few per step)

1. Agent setup and docs skeleton (`CLAUDE.md`, agents, `DECISIONS.md`,
   `AGENT-LOG.md`, this design).
2. Makefile + `.gitattributes`; same sources and libraries as `gcc -o dealerdesk *.c -lm`.
3. `DEALERDESK_TODAY` hook; golden runner; golden snapshots of the original
   behaviour.
4. Unit tests for `calc_quote` as it is.
5. CI workflow (build, tests, sanitizers, Windows artifact).
6. Fix: empty fields (failing test first).
7. Version in one place, bump to v2.4 (header-only snapshot diff).
8. TICKET-142: pricing + unit tests → quote screen → add customer + toggle →
   invoice field + view → rollback test.
9. Release workflow, README corrections, CHANGELOG.
10. `NOTES.md`.

## 13. Left to the builder

- Exact names and layout of test files and helper macros.
- Exact scenario list beyond the minimum in §8.
- Whether the golden runner is one script or a Makefile target plus a script.
- Wording of commit messages (must explain why).
