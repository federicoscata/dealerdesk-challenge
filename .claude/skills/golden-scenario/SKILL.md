---
name: golden-scenario
description: Add or update a golden-master test scenario for DealerDesk (tests/golden). Use when a change needs a test that pins what the program prints and writes, when showing a bug before fixing it (KNOWN_FAILURE), or when a snapshot must be re-recorded after an intended change.
---

# Golden scenarios

A golden scenario runs the real `dealerdesk` binary with scripted keystrokes
on a copy of the fixture data and compares, byte for byte, what it printed
and the data files it left behind. Read `tests/golden/run.sh` once: its
header documents every option below.

## 1. Decide what the scenario proves

One behaviour per scenario, named after it (`fleet-sale-then-toggle-retail`,
not `test3`). Names must differ by more than letter case: on Windows
`sale-confirm-y` and `sale-confirm-Y` are the same directory.

## 2. Write the keystrokes

`tests/golden/<name>/input.txt`, one answer per line.

- **ENTER after every action.** Every screen that is not a menu (lists,
  find, add, change price, reserve, toggle, quote, sell, view, Help) ends
  with "Press ENTER to continue...", and so does "Invalid option" on a menu:
  each needs an empty line.
- **The trap: on a menu, an empty or non-numeric line counts as 0** (Back,
  or Exit on the main menu). A missing or extra line does not fail loudly;
  the program silently goes elsewhere. Read the recorded `screen.txt` and
  check it ends where you meant.
- End with `0` lines back to the main menu and `0` to exit (end of input
  also exits, with status 0).
- Y/N questions count as yes when the answer starts with `Y` or `y`
  (so `Yes` is yes).

Menus and prompts, as `main.c` asks them:

    Main:       1 Stock  2 Customers  3 Quote  4 Sell vehicle  5 Invoices  9 Help  0 Exit
    Stock:      1 List stock  2 List all  3 Add vehicle  4 Find by plate
                5 Change price  6 Reserve / release  0 Back
      3 Add vehicle:   Plate, Make, Model, Year, Mileage, Cost price, List price
                       (nothing is asked when the stock file is full)
      4 Find by plate: Plate (exact match, case-sensitive)
      5 Change price:  Vehicle ID, New price (stops after Vehicle ID if unknown)
      6 Reserve:       Vehicle ID
    Customers:  1 List  2 Add  3 Find  4 Fleet / retail customer  0 Back
      2 Add:   Name, Phone, Email, Trade customer (Y/N)?, then
               Fleet customer (Y/N)? only when the trade answer is not yes
               (nothing is asked when the customer file is full)
      3 Find:  Name contains (substring, case-sensitive)
      4 Fleet / retail: Customer ID (toggles R <-> F, refuses T)
    3 Quote:    Vehicle ID, Customer ID, Discount %, Trade-in
                (stops after Vehicle ID if the vehicle is unknown or sold,
                 after Customer ID if the customer is unknown)
    4 Sell:     as Quote, then Confirm sale (Y/N)?
                (nothing is asked when the invoice file is full)
    Invoices:   1 List  2 View (Invoice no)  0 Back

New IDs come from `tests/fixtures/data/next_ids.dat`: the first new vehicle
is 1013, customer 2009, invoice 50233.

## 3. Data

- Default: a copy of `tests/fixtures/data` (the original sample data).
- `data/`: files copied over the fixture (an `F` customer, a 12-field
  invoice, a file with comment lines...). Copy the whole fixture file and
  edit it.
- `REMOVE_FILES`: data file names to delete before the run.
- `NO_DATA`: start without a `data/` directory (not combinable with the
  two above).
- Restarts: `input2.txt`, `input3.txt`... run in order on the same data;
  their output goes to `screen2.txt`, `screen3.txt`.
- The sale date is fixed (`DEALERDESK_TODAY=2026-12-04`).

## 4. Record and check

Record only your scenario:

    make
    bash tests/golden/run.sh --update <name>
    make test

`make golden-update` re-records every scenario and silently overwrites any
snapshot that changed. Use it only when the whole suite must change on
purpose (for example a version bump), and check the diff afterwards.

- Check every value in the new snapshot against a source you did not type:
  the program before your change, a real invoice in `data/invoices.dat`, or
  a script reproducing `calc_quote`. Never mental arithmetic.
- Compare with the program before your change. Use the commit just before
  it as `<base>` (it has a Makefile); for older commits build with
  `gcc -o dealerdesk *.c -lm`:

      git archive <base> | tar -x -C /tmp/base && make -C /tmp/base
      BIN=/tmp/base/dealerdesk bash tests/golden/run.sh <name>

  A scenario for new behaviour must FAIL there; one that pins existing
  behaviour must PASS. (The original program, a2ba708, prints v2.3 in every
  header, so every scenario fails against it; use `make test-rollback` for
  that comparison.)
- Never leave an empty directory under `expected/` (git does not keep it).

## 5. Showing a bug before fixing it

This is the one case where `expected/` is edited by hand (CLAUDE.md allows
it).

1. Record the scenario, then edit ONLY the wrong lines of `expected/` to
   what a correct program would print (use the same `printf` formats as
   `main.c`).
2. Add `KNOWN_FAILURE` with a one-line reason. The suite reports `XFAIL`
   and stays green. Commit.
3. Fix the code. The scenario now reports `XPASS`, which fails the suite
   until you delete `KNOWN_FAILURE`. Commit the fix and the deletion together.

## 6. When an existing snapshot changes

Only on purpose. List every changed `expected/` file in the commit message
with the reason, and check that nothing else changed (for example
`git diff -U0 tests/golden` contains only the lines you expect).
