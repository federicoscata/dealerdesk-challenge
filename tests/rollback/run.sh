#!/usr/bin/env bash
#
# Rollback test: the documented rollback is "copy dealerdesk.old back".
# Data written by this version must survive the original binary (commit
# a2ba708) reading AND saving it, and must load again in this version.
#
#   1. data/ holds files as this version writes them: customer 2008 of type
#      F and invoice 50233 with the 12th (fleet) field.
#   2. The original binary runs input-old.txt on that data: it quotes the
#      fleet customer, views the fleet invoice, adds a customer (saves
#      customers.dat) and makes a sale (saves invoices.dat).
#   3. Checks after step 2: customer 2008 is still type F; invoice 50233
#      keeps fields 1-11 byte for byte (only the fleet breakdown may go).
#      Known limit: customer 2050 (fleet, empty email) is corrupted by the
#      original loader, exactly as any record with an empty field was
#      before this work; the check pins that documented behaviour.
#   4. This version runs input-new.txt on the result: it reads everything
#      back, then adds a customer and sells to the fleet customer, so it
#      saves both files again.
#   5. Checks after step 4: customer 2008 is written back as type F; the
#      new fleet invoice 50235 has its 12th field.
#   6. Screens and final data are compared with expected/. The original
#      binary dates its sale (invoice 50234) with the real clock, so only
#      that date is replaced by <today>; this version runs with a fixed
#      date.
#
# Usage: tests/rollback/run.sh [--update]
#   BIN            this version's binary (default: ./dealerdesk)
#   ROLLBACK_BASE  commit of the original program (default: a2ba708)

set -u

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
DIR="$ROOT/tests/rollback"
BASE=${ROLLBACK_BASE:-a2ba708}
BIN=${BIN:-$ROOT/dealerdesk}
CC=${CC:-gcc}
NEW_TODAY=2001-01-01

case $BIN in
    /*) ;;
    *) BIN=$PWD/$BIN ;;
esac

update=0
[ "${1:-}" = "--update" ] && update=1

if [ ! -x "$BIN" ]; then
    echo "rollback: binary not found: $BIN (run make first)" >&2
    exit 2
fi

work=$(mktemp -d) || exit 2
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/old-src" "$work/run" "$work/actual/data"

if ! git -C "$ROOT" cat-file -e "$BASE^{commit}" 2>/dev/null; then
    echo "rollback: commit $BASE not available (shallow clone? use fetch-depth: 0)" >&2
    exit 2
fi
if ! git -C "$ROOT" archive "$BASE" | tar -x -C "$work/old-src"; then
    echo "rollback: cannot extract commit $BASE" >&2
    exit 2
fi
if ! (cd "$work/old-src" && $CC -o "$work/dd-old" ./*.c -lm); then
    echo "rollback: cannot build the original program" >&2
    exit 2
fi

cp -R "$DIR/data" "$work/run/data"

fail=0
check() {
    if eval "$2"; then
        echo "PASS   $1"
    else
        echo "FAIL   $1"
        fail=1
    fi
}

(cd "$work/run" && "$work/dd-old" < "$DIR/input-old.txt" > "$work/actual/screen-old.txt" 2>&1)
check "original binary exits normally" "[ $? -eq 0 ]"

check "original binary keeps customer 2008 as type F" \
    "grep -q '^2008|Greenway Taxis|.*|F\$' '$work/run/data/customers.dat'"
check "known limit (as before this work): original binary loses the fleet type of 2050 (empty email)" \
    "grep -q '^2050|Fleet No Email|0100|F|R\$' '$work/run/data/customers.dat'"
check "original binary keeps invoice 50233 amounts (fields 1-11)" \
    "grep -q '^50233|2026-11-20|1003|2008|15995.00|946.90|15048.10|3039.62|205.00|0.00|18292.72' '$work/run/data/invoices.dat'"

(cd "$work/run" && DEALERDESK_TODAY=$NEW_TODAY "$BIN" < "$DIR/input-new.txt" > "$work/actual/screen-new.txt" 2>&1)
check "this version exits normally on the result" "[ $? -eq 0 ]"

check "this version writes customer 2008 back as type F" \
    "grep -q '^2008|Greenway Taxis|.*|F\$' '$work/run/data/customers.dat'"
check "this version stores the fleet part of its new invoice" \
    "grep -q '^50235|$NEW_TODAY|.*|[0-9.]*|[0-9.]*\$' '$work/run/data/invoices.dat' && [ \$(grep '^50235|' '$work/run/data/invoices.dat' | tr -cd '|' | wc -c) -eq 11 ]"

cp -R "$work/run/data/." "$work/actual/data/"
replace() {
    sed "$1" "$2" > "$2.tmp" && mv "$2.tmp" "$2"
}
replace 's/^50234|[0-9-]*|/50234|<today>|/' "$work/actual/data/invoices.dat"
replace 's/\(INVOICE 50234    Date: \)[0-9-]*/\1<today>/' "$work/actual/screen-new.txt"

if [ $update -eq 1 ]; then
    if [ $fail -ne 0 ]; then
        echo "rollback: checks failed, not recording" >&2
        exit 1
    fi
    rm -rf "$DIR/expected"
    cp -R "$work/actual" "$DIR/expected"
    echo "rollback: expected/ recorded"
    exit 0
fi

cp -R "$DIR/expected" "$work/expected"
if (cd "$work" && diff -r -u expected actual > diff.txt 2>&1); then
    echo "PASS   screens and data match expected/"
else
    echo "FAIL   screens and data differ from expected/"
    cat "$work/diff.txt"
    fail=1
fi

[ $fail -eq 0 ] && echo "rollback: passed" || echo "rollback: FAILED"
exit $fail
