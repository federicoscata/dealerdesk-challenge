# DealerDesk safe delivery + TICKET-142 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Give DealerDesk a reproducible build, tests that pin today's behaviour to the penny, CI and a tag-based release, then ship TICKET-142 (4% fleet discount) through that pipeline.

**Architecture:** No restructuring of the app. A Makefile replaces the one-line gcc build; a bash golden-master runner drives the real binary with scripted keystrokes on a copy of fixture data and diffs screen output and `.dat` files; a framework-free C file unit-tests `calc_quote`; GitHub Actions runs everything. The feature adds customer type `'F'`, a `fleet_disc` in `QUOTE`, an optional 12th invoice field, and one Customers-menu toggle.

**Tech Stack:** C89 (gcc, clang, mingw-w64, Borland-compatible), GNU make, bash, GitHub Actions.

**Spec:** `docs/superpowers/specs/2026-12-04-dealerdesk-design.md`

## Global Constraints

- Everything committed is in English. No `Co-Authored-By` trailers.
- New and changed C code is C89: `/* */` comments only, declarations at block start, no `snprintf`, no C99 headers. Must pass `-std=c89 -pedantic -Wall -Wextra -Werror` once Task 5 lands.
- Non-fleet quotes, invoices and data files must not change by a single byte, except the header line in Task 8 (`v2.3` -> `v2.4`).
- Data files: no field added to customers; invoices gain an optional 12th field written only when `fleet > 0`. Today's binary must read new files and must not lose the `F` type when it saves.
- The code is the specification. Do not "fix" behaviour the design lists as document-only (plate search, Help screen, 15% cap, `-0.00`, negative trade-in, etc.).
- Golden snapshots (`tests/golden/*/expected/`) are never edited by hand except where a step says so; regenerate with `make golden-update` and state the reason in the commit message.
- Commit message: `<area>: <imperative summary>` + body lines `Why:`, `Unchanged:` (when relevant), `Verified:`.
- **Gate before every commit:** `make WERROR=1 test` green (from Task 5 on; plain `make test` before) -> run `quality-reviewer` and `regression-checker` agents in parallel on the diff -> show the human the diff and findings -> commit after their OK -> `git push origin <branch>`.
- Tag `v2.4` only in Task 15, after the human's explicit OK.
- Test date: `DEALERDESK_TODAY=2026-12-04`.

## Review Focus

1. A fleet customer saved with an empty email must still be fleet after a restart (field shifting would turn `F` into an email). Test: Task 10, scenario `fleet-add-no-email-restart`.
2. Changing a customer from fleet back to retail must not change invoices already issued to them: the stored fleet line stays. Test: Task 11, scenario `fleet-sale-then-toggle-retail`.
3. `invoices.dat` mixing 11-field and 12-field lines must round-trip with each line keeping its own shape (non-fleet lines stay 11 fields). Test: Task 11, scenario `invoices-mixed-shapes-roundtrip`.
4. A fleet quote with a salesman discount above the cap and a trade-in must clamp to 15% exactly as for retail. Test: Task 9, `test_fleet_cap_and_tradein`.
5. Answering Y to "Trade customer" must not ask the fleet question; answering N then Y must create `F`. Test: Task 10, scenarios `add-trade-no-fleet-question`, `add-fleet-customer`.

---

### Task 0: Toolchain (WSL) — needs the human's OK, modifies the PC

**Files:** none in the repo except local git config.

- [ ] **Step 1:** `wsl --install -d Ubuntu` (may require a reboot; the human creates the Linux user and password).
- [ ] **Step 2:** In Ubuntu: `sudo apt-get update && sudo apt-get install -y build-essential clang gcc-mingw-w64-i686 git`.
- [ ] **Step 3:** Repo-local line endings: `git config core.autocrlf false` in the repository.
- [ ] **Step 4: Verify** from the repository root in WSL: `gcc -o /tmp/dd *.c -lm && printf '0\n' | /tmp/dd` prints `Goodbye.` Expected: exit 0.

No commit.

### Task 1: Agent setup and decision log

**Files:**
- Create: `CLAUDE.md`, `.claude/agents/quality-reviewer.md`, `.claude/agents/regression-checker.md`, `docs/DECISIONS.md`, `docs/AGENT-LOG.md`
- Add to git: `docs/superpowers/specs/2026-12-04-dealerdesk-design.md`, `docs/superpowers/plans/2026-12-04-dealerdesk.md`

- [ ] **Step 1: `CLAUDE.md`** — sections: What this is; Build & test (`make`, `make test`, `make golden-update`, `make test-rollback`); Rules (the Global Constraints above, verbatim in substance); Workflow (the per-commit gate); Where decisions go (`docs/DECISIONS.md`, `docs/AGENT-LOG.md`).
  Plus a **Verify, don't infer** section: every claim about code, data or numbers that goes into a commit message, `DECISIONS.md` or `NOTES.md` cites the command or test that proves it; format/compatibility claims are proved in both directions and through a full read -> save -> re-read cycle with the real binaries; facts about repository content come from git (`git ls-files --eol`, `git show`), not the working copy; expected numbers in tests come from the original program or an executed calculation, cross-checked with real invoices, never mental arithmetic; when a new test fails, re-check the expected value before touching the code.
- [ ] **Step 2: `quality-reviewer.md`** — frontmatter `name: quality-reviewer`, tools `Read, Grep, Glob, Bash`, read-only. Checks: C89 compliance; buffer sizes vs `fgets`/`strncpy`/`sscanf`; NUL termination; `fopen` failures; no new global state; style of surrounding code (4 spaces, `static` helpers, K&R braces); English only; no comments that restate code. Output: one line per finding `path:line: severity: problem. fix.`
- [ ] **Step 3: `regression-checker.md`** — frontmatter `name: regression-checker`, read-only. Input: diff + list of intended changes. Must: run `make test` (and `make test-rollback` when present); list every changed file under `tests/golden/*/expected/` and match each to a declared intent, else flag REGRESSION; for any change to `dbfile.c`/`globals.h`, check old file -> new binary and new file -> old binary (base `a2ba708`); confirm non-fleet output unchanged; for every factual claim in the commit message look for the proof (test, command output) and flag `UNVERIFIED` when it is missing. Output: verdict `CLEAN` / `REGRESSION` / `UNVERIFIED` + evidence.
- [ ] **Step 4: `docs/DECISIONS.md`** — table `Date | Decision | Alternatives | Why`, seeded with the decisions in the design §3, §4, §6, §7 (one row each).
- [ ] **Step 5: `docs/AGENT-LOG.md`** — three entries, each with *What it said / How it was caught / What changed / Prevention*: (1) 6th-field rollback claim, caught by the user's question on the data model; (2) CRLF claim, caught by `git ls-files --eol`; (3) salesman discount 307.11 instead of 307.10 in a planned test, caught by recomputing all planned values with a script. Common root cause: stating reasoning as fact without executing; prevention = the Verify, don't infer rule + rollback test + `.gitattributes` + unit tests.
- [ ] **Step 6: Commit** `docs: add agent setup, decision log and approved design`. Push `main` to `origin` (first push carries the original history).

### Task 2: Reproducible build

**Files:** Create `Makefile`, `.gitattributes`; modify `.gitignore` (create).

**Interfaces — Produces:** make targets `all` (binary `dealerdesk`), `test`, `test-unit`, `test-golden`, `golden-update`, `test-rollback`, `clean`; variables `CC ?= gcc`, `WERROR` (`make WERROR=1` adds `-Werror`), `CFLAGS_EXTRA` (appended, used by the sanitizer job), base `CFLAGS = -std=c89 -pedantic -Wall -Wextra -O2`, `LDLIBS = -lm`. Targets not yet backed by files print `not implemented yet` and exit 0 until their task.

- [ ] **Step 1:** `.gitattributes`: `* text=auto eol=lf`. Then `git add --renormalize .` and confirm `git status` shows no content change to tracked files (repo already stores LF).
- [ ] **Step 2:** `.gitignore`: `dealerdesk`, `dealerdesk.exe`, `tests/test_calc`, `/tmp-*`.
- [ ] **Step 3:** Write `Makefile` with the interface above; sources `main.c calc.c dbfile.c screen.c`.
- [ ] **Step 4: Verify** `make clean && make` builds; `printf '0\n' | ./dealerdesk` prints `Goodbye.`. Record every compiler warning verbatim in the commit body (they are fixed in Task 5, after the golden net exists).
- [ ] **Step 5: Commit** `build: add Makefile and force LF checkouts`.

### Task 3: Fixed test date and golden runner

**Files:** Modify `main.c` (`sell_vehicle`, the `strftime` line ~396). Create `tests/golden/run.sh`, `tests/fixtures/data/` (copy of `data/*.dat` from `a2ba708`), first scenario `tests/golden/main-menu-exit/`.

**Interfaces — Produces:**
- Env hook: if `getenv("DEALERDESK_TODAY")` is non-NULL and exactly 10 chars, copy it into `i->date`; otherwise unchanged `strftime(... localtime(&now))`.
- `tests/golden/run.sh [--update] [scenario ...]`, env `BIN` (absolute path, default `$PWD/dealerdesk`). Per scenario dir: `input.txt` (+ optional `input2.txt`, `input3.txt` run in order against the same data, to model restarts), optional `data/` overlay copied over the fixture, optional `KNOWN_FAILURE` (one-line reason). Expected: `expected/screen.txt` (`screen2.txt`, ...) and `expected/data/{stock,customers,invoices,next_ids}.dat`. Runs in `mktemp -d`, `cd` there, `DEALERDESK_TODAY=2026-12-04 "$BIN" < input.txt > screen.txt`. Result per scenario: `PASS`, `FAIL` (prints `diff -u`), `XFAIL` (mismatch with `KNOWN_FAILURE`), `XPASS` (match with `KNOWN_FAILURE` — counts as failure so the marker gets removed). Exit 1 on any FAIL/XPASS. `--update` rewrites `expected/` and refuses scenarios that have `KNOWN_FAILURE`.
- Make: `test-golden` runs it; `golden-update` runs it with `--update`.

- [ ] **Step 1:** Implement the env hook (C89, `<stdlib.h>` already included). **Commit** `test: let tests fix the sale date via DEALERDESK_TODAY` (`Unchanged:` production never sets it).
- [ ] **Step 2:** Write `run.sh` and the fixture; scenario `main-menu-exit` with `input.txt` = `0`.
- [ ] **Step 3: Verify** `make golden-update && make test-golden` -> `PASS main-menu-exit`. Then corrupt one char in its `expected/screen.txt`, run -> `FAIL` with diff, restore. Create a temp scenario with `KNOWN_FAILURE` and wrong expected -> `XFAIL`; make expected right -> `XPASS` and exit 1; delete temp scenario.
- [ ] **Step 4: Commit** `test: add golden-master runner`.

### Task 4: Golden snapshots of current behaviour

**Files:** `tests/golden/<scenario>/` only. Snapshots are recorded from the **unmodified** product code (only the Task 3 hook exists).

Commit per group, each `test: record golden snapshots of current behaviour (<group>)`:

- [ ] **Step 1: quotes** — `quote-retail-no-discount` (1003/2001), `quote-trade-7.5` (1003/2002/7.5/0 -> TOTAL 16214.01), `quote-discount-negative` (-5), `quote-discount-15`, `quote-discount-15.01`, `quote-discount-100`, `quote-discount-12.345` (shows `12.3%`), `quote-half-penny` (1009 is sold: use 1003 with a fixture overlay setting price 9295.00, 7.5%), `quote-tiny-discount` (0.001), `quote-tradein-positive`, `quote-tradein-negative`, `quote-tradein-over-total`, `quote-tradein-3-decimals` (1234.565), `quote-odd-customer-type` (overlay with types `t`, `F`, and a 4-field customer), `quote-reserved-vehicle` (1006), `quote-sold-vehicle` (1001), `quote-unknown-vehicle`, `quote-unknown-customer`.
- [ ] **Step 2: sales and invoices** — `sale-confirm-y`, `sale-confirm-Y`, `sale-confirm-Yes`, `sale-cancel-N` (data unchanged), `sale-no-discount-then-view` (shows `-0.00`), `view-invoice-50230`, `view-invoice-50231`, `view-invoice-50232`, `view-invoice-unknown`, `view-invoice-missing-customer-vehicle` (overlay), `list-invoices`, `sale-price-3-decimals-before-after-restart` (change price 10495.555, quote, exit; `input2.txt` quote again).
- [ ] **Step 3: data files** — `roundtrip-load-save` (any save, e.g. reserve+release 1002: all `.dat` identical to fixture), `comment-and-blank-lines-dropped` (overlay with `#` and empty lines), `missing-data-dir` (overlay mechanism: runner option file `NO_DATA` meaning start with no `data/`; document it in `run.sh`), `missing-next-ids`, `customers-over-limit` (overlay of 501 lines generated once and committed).
- [ ] **Step 4: input and screens** — `long-input-truncated`, `pipe-in-name` (`A|B` -> `A/B`), `menu-letter-exits`, `menu-invalid-option`, `eof-mid-flow`, `list-stock`, `list-all-vehicles`, `list-customers-truncation` (overlay with 47-char name), `find-customer-empty`, `find-plate-duplicate` (overlay), `find-plate-case` (search `YF20 HBN` -> not found: documents the plate bug), `reserve-release`, `reserve-sold`, `add-vehicle-rejected-keeps-id`, `add-customer-rejected-keeps-id`, `help-screen`.
- [ ] **Step 5: known failures (empty fields)** — `empty-email-trade-restart`: `input.txt` adds `Trade No Email`, phone `0123`, email empty, trade Y, exits; `input2.txt` lists customers. `empty-make-vehicle-restart`: adds a vehicle with empty make, price 7000, exits; `input2.txt` finds it by plate. Record with `--update` on a copy without the marker, then **edit by hand** only the wrong lines of `expected/` to the correct values (`Trade`; make empty and price `7000.00`), add `KNOWN_FAILURE` = `strtok skips empty fields (design §6)`. Verify both report `XFAIL`.

### Task 5: Unit tests for pricing, warnings fixed, -Werror on

**Files:** Create `tests/test_calc.c`; modify `Makefile` (`test-unit` builds `tests/test_calc` from `tests/test_calc.c calc.c -lm` and runs it); modify only the lines named in Task 2's warning list.

**Interfaces — Produces:** in `tests/test_calc.c`: `CHECK_MONEY(expected_str, value)` compares `sprintf("%.2f", value)` with `expected_str` and reports file:line; `main` returns 0 when every check passes, 1 otherwise (a raw failure count would wrap as an exit status).

- [ ] **Step 1: Write tests** (they must pass against current `calc.c`):
  - `test_invoice_50230`: `calc_quote(&q, 9295.00, 'R', 5, 1500)` -> disc `464.75`, net `8830.25`, vat `1796.05`, total `9331.30`.
  - `test_invoice_50231`: `13495.00, 'T', 0, 0` -> trade_disc `1349.50`, net `12145.50`, vat `2459.10`, total `14809.60`.
  - `test_invoice_50232`: `10495.00, 'R', 8, 0` -> disc `839.60`, net `9655.40`, vat `1961.08`, total `11821.48`.
  - `test_trade_and_salesman`: `15995.00, 'T', 7.5, 0` -> trade `1599.50`, disc `1079.66`, net `13315.84`, vat `2693.17`, total `16214.01`.
  - `test_cap`: pct `20` -> `disc_pct == 15`; pct `-5` -> `disc_pct == 0`.
  - `test_fees_constant`: delivery `150.00`, reg_fee `55.00`.
- [ ] **Step 2: Run** `make test-unit` -> all pass.
- [ ] **Step 3: Commit** `test: add unit tests for calc_quote`.
- [ ] **Step 4:** Fix each recorded warning without changing behaviour; `make WERROR=1 test` green, **no golden diff**. **Commit** `build: fix compiler warnings, build with -Werror` (skip if Task 2 recorded none; still make CI use `WERROR=1`).

### Task 6: CI

**Files:** Create `.github/workflows/ci.yml`.

- [ ] **Step 1:** Jobs on `push` and `pull_request`: `test` matrix `cc: [gcc, clang]` -> `make CC=${{ matrix.cc }} WERROR=1 test`; `sanitizers` -> `make clean && make CC=clang WERROR=1 CFLAGS_EXTRA="-fsanitize=address,undefined -fno-omit-frame-pointer" test` ; `windows-binary` -> `make CC=i686-w64-mingw32-gcc WERROR=1 all` (output `dealerdesk.exe`), upload artifact. (`test-rollback` job is added in Task 12.)
- [ ] **Step 2: Commit** `ci: build and test on every push`; push; open the Actions run and confirm all jobs green. If a job fails, fix in a follow-up commit (never amend a pushed commit).

### Task 7: Fix empty fields shifting on reload

**Files:** Modify `dbfile.c` (all four `load_*` that use `strtok`).

**Interfaces — Produces:** `static char *next_field(char **cur)` — returns the field up to the next `|` (terminating it), `""` for an empty field, `NULL` when `*cur` is `NULL`; advances `*cur` past the `|` or sets it to `NULL` at end of line.

- [ ] **Step 1:** Confirm `make test-golden` shows `XFAIL` for the two empty-field scenarios.
- [ ] **Step 2:** Implement `next_field`; replace `strtok(line, "|")` with `cur = line; t = next_field(&cur);` and `strtok(NULL, "|")` with `t = next_field(&cur);`. Keep every `t ? ... : default` as is.
- [ ] **Step 3:** Remove both `KNOWN_FAILURE` files. `make WERROR=1 test` -> all `PASS`, no other golden diff.
- [ ] **Step 4: Commit** `fix: preserve empty fields when loading data files` (`Unchanged:` lines without empty fields load as before; save format untouched).

### Task 8: Version in one place, bump to v2.4

**Files:** Create `version.h`; modify `screen.c` (`header`).

**Interfaces — Produces:** `#define DD_VERSION "v2.3"` in `version.h`; `header()` prints `"  DEALERDESK " DD_VERSION " %44s\n"`.

- [ ] **Step 1:** Introduce `version.h` with `v2.3`; `make WERROR=1 test` -> no golden diff. **Commit** `refactor: define the version in one place`.
- [ ] **Step 2:** Change to `v2.4`; `make golden-update`; verify `git diff -U0 tests/golden | grep '^[-+][^-+]' | grep -v 'DEALERDESK v2\.[34]'` prints nothing. **Commit** `release: bump version to v2.4` (`golden: only the header line changes`).

### Task 9: Fleet pricing (branch `ticket-142` from here)

**Files:** Modify `calc.h`, `calc.c`, `tests/test_calc.c`.

**Interfaces — Produces:** `QUOTE` gains `double fleet_disc;` right after `trade_disc`. `calc_quote` signature unchanged. Rules: `if (cust_type == 'T') trade_disc = rnd2(list * 0.10); else if (cust_type == 'F') fleet_disc = rnd2(list * 0.04);` salesman base `list - trade_disc - fleet_disc`; `net = list - trade_disc - fleet_disc - disc`.

- [ ] **Step 0:** `git switch -c ticket-142`.
- [ ] **Step 1: Write failing tests:**
  - `test_fleet_greenway`: `10495.00, 'F', 2, 0` -> fleet_disc `419.80`, trade_disc `0.00`, disc `201.50`, net `9873.70`, vat `2004.74`, total `12083.44`.
  - `test_fleet_no_salesman`: `10495.00, 'F', 0, 0` -> fleet `419.80`, net `10075.20`, vat `2045.04`, total `12325.24`.
  - `test_trade_never_fleet`: `'T'` -> fleet_disc `0.00`.
  - `test_odd_types_no_discounts`: `'R'`, `'t'`, `'f'`, `'X'` -> trade and fleet `0.00`.
  - `test_fleet_cap_and_tradein`: `10495.00, 'F', 15.01, 1000` -> disc_pct `15`, disc `1511.28`, net `8563.92`, vat `1742.78`, total `9511.70`.
- [ ] **Step 2:** `make test-unit` -> the fleet tests FAIL (field missing / zero).
- [ ] **Step 3:** Implement per Interfaces.
- [ ] **Step 4:** `make WERROR=1 test` -> unit PASS; golden all PASS except `quote-odd-customer-type`, whose overlay customer of type `F` now gets 4%. Re-record it with `make golden-update` and declare it in the commit (`golden: quote-odd-customer-type, type F now priced as fleet`); no other snapshot may change.
- [ ] **Step 5: Commit** `feat: apply 4% fleet discount in calc_quote`; push branch.

### Task 10: Fleet on screens and customer management

**Files:** Modify `main.c` (`print_quote`, `print_cust_row`, `add_customer`, `customer_menu`, new `static void toggle_fleet(void)`).

**Interfaces — Consumes:** `QUOTE.fleet_disc` (Task 9).

- [ ] **Step 1: Write golden scenarios (expected written by hand from the design, then verified):**
  - `fleet-quote-greenway`: overlay customers with 2008 type `F`; quote vehicle 1003 (15995.00), customer 2008, discount 2, trade-in 0 -> header `Customer : Greenway Taxis (Fleet)`, line `  Fleet discount           %12.2f` with `-639.80` placed where `Trade discount` would be, then `Discount ( 2.0%)` `-307.10`, net `15048.10`, VAT `3039.62`, TOTAL `18292.72`.
  - `add-fleet-customer`: Trade N, Fleet Y -> `customers.dat` line ends `|F`; list shows `Fleet`.
  - `add-trade-no-fleet-question`: Trade Y -> no `Fleet customer (Y/N)?` prompt in screen; line ends `|T`.
  - `toggle-retail-fleet-retail`: menu 2, 4, `2008` -> `Customer 2008 is now FLEET.`; again -> `... is now RETAIL.`.
  - `toggle-trade-refused`: `2002` -> `Customer is a trade customer.`, data unchanged.
  - `toggle-unknown`: `9999` -> `Customer not found.`.
  - `fleet-add-no-email-restart`: add fleet customer with empty email; `input2.txt` lists -> still `Fleet`.
- [ ] **Step 2:** `make test-golden` -> these FAIL, all others PASS.
- [ ] **Step 3:** Implement. Menu text `  4. Fleet / retail customer` before `  0. Back`. Prompt after trade N: `  Fleet customer (Y/N)? `. Toggle mirrors `reserve_vehicle`: header `Fleet / Retail Customer`, `read_int("  Customer ID : ")`, messages as in the design §7.3; rule `T` refused, `F` -> `R`, anything else -> `F`; `save_customers()` on change. `(Fleet)`/`Fleet` labels for `'F'` in quote header and list. `Fleet discount` line printed `if (q->fleet_disc > 0)` in the trade line's position with the same format.
- [ ] **Step 4:** `make WERROR=1 test` -> all PASS; no existing snapshot changed except scenarios whose input reaches the Customers menu (the new menu line) and `quote-odd-customer-type` (`(Fleet)` label and fleet line) — list them in the commit as intended.
- [ ] **Step 5: Commit** in two parts: `feat: show fleet discount on quotes` (print_quote + labels + quote scenario) and `feat: add and toggle fleet customers` (add_customer, menu, toggle + scenarios).

### Task 11: Fleet on invoices

**Files:** Modify `globals.h` (`INVOICE` gains `double fleet;` as last member), `dbfile.c` (`load_invoices` reads optional 12th field, default 0; `save_invoices` appends `|%.2f` only when `fleet > 0`), `main.c` (`sell_vehicle` sets `i->fleet = q.fleet_disc;` and `i->disc = q.trade_disc + q.fleet_disc + q.disc;`; `view_invoice` prints `Discounts` as `-(p->disc - p->fleet)` and, when `p->fleet > 0`, `  Fleet discount           %12.2f` right after it).

- [ ] **Step 1: Write golden scenarios:**
  - `fleet-sale-and-view`: overlay 2008 = `F`; sell 1003 to 2008, 2%, 0, Y; view the new invoice -> `Discounts -307.10`, `Fleet discount -639.80`, `invoices.dat` new line has 12 fields ending `|639.80`.
  - `view-invoice-50232-after-greenway-fleet`: overlay 2008 = `F`; view 50232 -> byte-identical to `view-invoice-50232/expected/screen.txt` body.
  - `fleet-sale-then-toggle-retail`: sell to fleet 2008, toggle 2008 to retail, view invoice -> fleet line still there.
  - `invoices-mixed-shapes-roundtrip`: after a fleet sale, a retail sale -> retail line has 11 fields, fleet line 12, original three untouched.
- [ ] **Step 2:** Run -> FAIL. **Step 3:** Implement. **Step 4:** `make WERROR=1 test` all PASS, no other snapshot changes.
- [ ] **Step 5: Commit** `feat: store and show the fleet discount on invoices`.

### Task 12: Rollback test

**Files:** Create `tests/rollback/run.sh`, `tests/rollback/data/` (fixture + 2008 as `F` + one 12-field invoice), `tests/rollback/input.txt`, `tests/rollback/expected/`; Makefile `test-rollback`; CI job `rollback` (checkout with `fetch-depth: 0`).

- [ ] **Step 1:** `run.sh` builds the original binary: `git archive a2ba708 | tar -x -C "$tmp/src"` then `gcc -o "$tmp/dd-old" "$tmp"/src/*.c -lm`; runs it on a copy of `tests/rollback/data` with `input.txt` = quote 1003 for 2008 (expect `(Retail)`, no fleet line), view the 12-field invoice (expect `Discounts` = full discount, totals intact), add customer `Rollback Check` (forces `save_customers`), exit. Asserts: screen equals `expected/screen.txt`; `customers.dat` still contains a line starting `2008|` and ending `|F`.
- [ ] **Step 2:** `make test-rollback` -> PASS. **Commit** `test: prove today's binary can read and keep data written by v2.4`; push.

### Task 13: Pull request

- [ ] **Step 1:** Open PR `ticket-142` -> `main` in the `origin` repository (GitHub web or `gh`), body: ticket summary, acceptance criteria each mapped to its test, assumptions from design §7.
- [ ] **Step 2:** Wait for CI green; run both review agents on the whole branch diff; show the human.
- [ ] **Step 3:** After his OK, merge with a **merge commit**; `git switch main && git pull`.

### Task 14: Release automation and documentation

**Files:** Create `.github/workflows/release.yml`, `CHANGELOG.md`; modify `README.md`, `RELEASE.txt`.

- [ ] **Step 1:** `release.yml` on tag `v*`: `make WERROR=1 test`, build Linux `dealerdesk` and `i686` `dealerdesk.exe`, extract the tag's section from `CHANGELOG.md`, create the GitHub release with both binaries. **Commit** `ci: publish binaries on version tags`.
- [ ] **Step 2:** `CHANGELOG.md` (Keep a Changelog) `## [2.4] - <date>`: Added fleet discount (with the staff note "Fleet discount is now automatic: do not enter it in the Discount field"); Added Customers -> Fleet / retail customer; Fixed empty fields shifting on reload; Changed documentation corrected to match the program. **Commit** `docs: add changelog`.
- [ ] **Step 3:** `README.md`: build/test via make, pricing rules as implemented (10% trade, VAT on net + delivery, delivery vatable, 15% cap, no PIN, plates stored as typed), data path `./data`, version 2.4, each corrected point followed by `> [!NOTE]` "Documentation corrected in 2.4. Earlier versions of this README said … Pricing has not changed." `RELEASE.txt`: tag-based steps first, old manual steps kept as fallback. **Commit** `docs: make the README describe the program as it behaves`.

### Task 15: NOTES and release

**Files:** Create `NOTES.md` (≤ 2 pages).

- [ ] **Step 1:** Sections: What I changed and why in this order; How I worked with the agent (setup, gate, the AGENT-LOG entries incl. at least one mistake and how it was caught); Assumptions (design §3, §7); Next steps (design §6 document-only list, mingw validation on Windows, in-app fleet warning, Edit customer).
- [ ] **Step 2: Commit** `docs: add NOTES`; push.
- [ ] **Step 3:** With the human's explicit OK: `git tag v2.4 && git push origin v2.4`; confirm the release has both binaries.
