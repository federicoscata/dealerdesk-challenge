This standard disclaimer states that the work is entirely fictional and any resemblance to real people, places, or events is coincidental.

DEALERDESK v2.4
===============

Dealer management for the showroom: stock, customers, quotes and invoices.

What changed in each version is in [CHANGELOG.md](CHANGELOG.md).
How and why this version was built is in [NOTES.md](NOTES.md).


QUICK START (Linux, macOS, or WSL on Windows)
---------------------------------------------

You need a C compiler (gcc or clang), make and bash. From the repository root:

    make
    ./dealerdesk

* Always run it from the repository root. It reads and writes the files in ./data
* Pick a menu option by typing its number and pressing ENTER. 0 goes back, and
  0 on the main menu exits.
* Every change (new vehicle, sale, ...) is saved to data/*.dat immediately.
  To put the sample data back:

      git checkout -- data


BUILD AND TEST
--------------

    make                  build ./dealerdesk (C89: main.c calc.c dbfile.c screen.c)
    make test             unit tests and golden-master tests
    make WERROR=1 test    the same with warnings as errors (what CI runs)
    make test-rollback    the original v2.3 program reads and saves data written by this version

The tests are described in [CLAUDE.md](CLAUDE.md) and
[docs/superpowers/specs/2026-12-04-dealerdesk-design.md](docs/superpowers/specs/2026-12-04-dealerdesk-design.md).

> [!NOTE]
> **Documentation corrected in 2.4.** Earlier versions of this README gave the
> build command `gcc -o dealerdesk main.c dbfile.c screen.c report.c`;
> `report.c` was removed in 2017 (commit `399a544`). The program is built from
> `main.c calc.c dbfile.c screen.c`.

Windows releases have been built with the Borland compiler on the old build PC.
CI also produces a 32-bit Windows binary with mingw-w64; it is not yet the
production build (see RELEASE.txt).


RUN
---

    ./dealerdesk

Data files are read from the `data` folder of the current directory:

    stock.dat       vehicles
    customers.dat   customers (type R = retail, T = trade, F = fleet)
    invoices.dat    invoices
    next_ids.dat    id counters

> [!NOTE]
> **Documentation corrected in 2.4.** Earlier versions of this README said the
> files are read from `C:\DEALERDESK\DATA`. The program has read `./data` since
> 2017 (commit `c06ceb2`).

Do NOT edit the .dat files by hand while the program is running!


MENU
----

    1. Stock
    2. Customers         (4. Fleet / retail customer: new in 2.4)
    3. Quote
    4. Sell vehicle
    5. Invoices
    9. Help
    0. Exit

> [!NOTE]
> **Documentation corrected in 2.4.** Earlier versions of this README listed
> "6. Reports (monthly sales, margin per vehicle)". Reports were removed in 2017
> (commit `399a544`); option 9 opens the Help screen.

The Help screen still says "5% trade discount", "manager PIN" and "plates
are converted to upper case". That text is out of date and is left unchanged
on purpose: staff see it, and changing what staff see is outside this release.
The rules below are the correct ones.


PLATES
------

Plates are stored exactly as typed (upper or lower case, with spaces), and
Find by plate matches them exactly.

> [!NOTE]
> **Documentation corrected in 2.4.** The Help screen and a comment in
> `main.c` say plates are converted to upper case. That conversion was
> removed in 2016 because it mangled cherished plates (commit `76169d5`).


PRICING RULES
-------------

The rules below are what the program does (`calc.c`); unit tests in
`tests/test_calc.c` check each of them.

* Trade customers get a 10% trade discount on the list price.

> [!NOTE]
> **Documentation corrected in 2.4.** Earlier versions of this README said
> "5% trade discount". The program has applied 10% since 2016 (commit
> `8ffd2ad`; invoice 50231). Pricing has not changed.

* Fleet customers get a 4% fleet discount on the list price (new in 2.4).
  A customer is either trade or fleet, never both.
* The salesman discount (Discount %) is taken off what remains after the trade
  or fleet discount. Anything above 15% is reduced to 15%; a negative value
  counts as 0.

> [!NOTE]
> **Documentation corrected in 2.4.** Earlier versions of this README said
> "Salesman discount is up to 10%. Anything above 10% asks for a manager
> PIN." The PIN was removed
> in 2019 (commit `a42d118`); the program has capped the discount at 15%
> since the first commit in this repository (2014, `160b42e`). Pricing has not changed.

* VAT (20%) is calculated on the net price plus delivery.

> [!NOTE]
> **Documentation corrected in 2.4.** Earlier versions of this README said
> "VAT (20%) is calculated on the list price. Discounts are then taken off
> the VAT inclusive price." The program has charged VAT on the discounted price since
> 2015 (commit `9dc21bb`, on the accountant's advice), and on delivery too
> (commit `3a46905`). Pricing has not changed.

* Delivery (150.00) and first registration (55.00) are added to every sale.
  Delivery is subject to VAT; registration is not.

> [!NOTE]
> **Documentation corrected in 2.4.** Earlier versions of this README said
> of both fees "Both are VAT exempt." Delivery has been vatable since 2015 (commit
> `3a46905`). Pricing has not changed.

* Trade-in value is taken off the final total.


RELEASE
-------

See RELEASE.txt


Problems: ask Phil (ext. 214).
