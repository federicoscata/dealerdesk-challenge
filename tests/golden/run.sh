#!/usr/bin/env bash
#
# Golden-master tests: run the real binary with scripted keystrokes on a copy
# of the fixture data and compare screen output and data files with the
# recorded snapshots.
#
# Usage: tests/golden/run.sh [--update] [scenario ...]
#   BIN      binary to test (default: ./dealerdesk at the repository root)
#
# Scenario directory tests/golden/<name>/:
#   input.txt, input2.txt, ...  keystrokes, one run each, same data (restarts)
#   data/                       files copied over the fixture before the runs
#   REMOVE_FILES                data file names (one per line) deleted before
#                               the runs
#   NO_DATA                     start with no data/ directory at all (cannot
#                               be combined with data/ or REMOVE_FILES)
#   KNOWN_FAILURE               one-line reason; mismatch reports XFAIL,
#                               a match reports XPASS (a failure: remove it)
#   expected/screen.txt, expected/screen2.txt, ...
#   expected/data/*.dat         data files after the last run (absent when
#                               the program ends with no data/ directory)
#
# Screen files capture stdout and stderr. A run that exits non-zero is an
# error and is never recorded.
#
# --update re-records expected/. Scenarios with KNOWN_FAILURE are skipped;
# naming one explicitly is an error.

set -u

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
GOLDEN="$ROOT/tests/golden"
FIXTURE="$ROOT/tests/fixtures/data"
BIN=${BIN:-$ROOT/dealerdesk}
TODAY=2026-12-04

case $BIN in
    /*) ;;
    *) BIN=$PWD/$BIN ;;
esac

update=0
if [ "${1:-}" = "--update" ]; then
    update=1
    shift
fi

if [ ! -x "$BIN" ]; then
    echo "golden: binary not found: $BIN (run make first)" >&2
    exit 2
fi
if [ ! -d "$FIXTURE" ]; then
    echo "golden: fixture not found: $FIXTURE" >&2
    exit 2
fi

named=0
if [ $# -gt 0 ]; then
    named=1
    scenarios=("$@")
else
    scenarios=()
    for d in "$GOLDEN"/*/; do
        [ -f "$d/input.txt" ] && scenarios+=("$(basename "$d")")
    done
fi

if [ ${#scenarios[@]} -eq 0 ]; then
    echo "golden: no scenarios found" >&2
    exit 2
fi

work=""
cleanup() {
    [ -n "$work" ] && rm -rf "$work"
    work=""
}
trap cleanup EXIT
trap 'cleanup; exit 130' INT TERM

pass=0
fail=0
xfail=0
xpass=0
updated=0

error() {
    echo "ERROR  $1: $2"
    fail=$((fail + 1))
}

for name in "${scenarios[@]}"; do
    dir="$GOLDEN/$name"
    if [ ! -f "$dir/input.txt" ]; then
        error "$name" "no input.txt"
        continue
    fi

    if [ $update -eq 1 ] && [ -f "$dir/KNOWN_FAILURE" ]; then
        if [ $named -eq 1 ]; then
            error "$name" "has KNOWN_FAILURE, refusing to re-record"
        else
            echo "SKIP   $name (KNOWN_FAILURE: not re-recorded)"
        fi
        continue
    fi

    inputs=("input.txt")
    i=2
    while [ -f "$dir/input$i.txt" ]; do
        inputs+=("input$i.txt")
        i=$((i + 1))
    done
    found=$(cd "$dir" && ls input*.txt | wc -l)
    if [ "$found" -ne ${#inputs[@]} ]; then
        error "$name" "input files must be input.txt, input2.txt, ... with no gaps"
        continue
    fi

    if [ -f "$dir/NO_DATA" ] && { [ -d "$dir/data" ] || [ -f "$dir/REMOVE_FILES" ]; }; then
        error "$name" "NO_DATA cannot be combined with data/ or REMOVE_FILES"
        continue
    fi

    work=$(mktemp -d) || { echo "golden: mktemp failed" >&2; exit 2; }
    mkdir -p "$work/run" "$work/actual"
    missing=""
    if [ ! -f "$dir/NO_DATA" ]; then
        cp -R "$FIXTURE" "$work/run/data"
        if [ -d "$dir/data" ]; then
            cp -R "$dir/data/." "$work/run/data/"
        fi
        if [ -f "$dir/REMOVE_FILES" ]; then
            while IFS= read -r f || [ -n "$f" ]; do
                [ -z "$f" ] && continue
                if [ -f "$work/run/data/$f" ]; then
                    rm -f "$work/run/data/$f"
                else
                    missing="$missing $f"
                fi
            done < "$dir/REMOVE_FILES"
        fi
    fi
    if [ -n "$missing" ]; then
        error "$name" "REMOVE_FILES names files that do not exist:$missing"
        cleanup
        continue
    fi

    crashed=""
    n=1
    for input in "${inputs[@]}"; do
        if [ $n -eq 1 ]; then
            screen="$work/actual/screen.txt"
        else
            screen="$work/actual/screen$n.txt"
        fi
        (cd "$work/run" && DEALERDESK_TODAY=$TODAY "$BIN" < "$dir/$input" > "$screen" 2>&1)
        rc=$?
        if [ $rc -ne 0 ]; then
            crashed="$input exited with status $rc"
            break
        fi
        n=$((n + 1))
    done
    if [ -n "$crashed" ]; then
        error "$name" "$crashed"
        cleanup
        continue
    fi

    if [ -d "$work/run/data" ]; then
        mkdir -p "$work/actual/data"
        cp -R "$work/run/data/." "$work/actual/data/"
    fi

    if [ $update -eq 1 ]; then
        rm -rf "$dir/expected"
        cp -R "$work/actual" "$dir/expected"
        echo "UPDATE $name"
        updated=$((updated + 1))
        cleanup
        continue
    fi

    if [ ! -d "$dir/expected" ]; then
        error "$name" "no expected/ (record it with make golden-update)"
        cleanup
        continue
    fi

    cp -R "$dir/expected" "$work/expected"
    if (cd "$work" && diff -r -u expected actual > diff.txt 2>&1); then
        if [ -f "$dir/KNOWN_FAILURE" ]; then
            echo "XPASS  $name (now matches: remove KNOWN_FAILURE)"
            xpass=$((xpass + 1))
        else
            echo "PASS   $name"
            pass=$((pass + 1))
        fi
    else
        if [ -f "$dir/KNOWN_FAILURE" ]; then
            echo "XFAIL  $name ($(head -n 1 "$dir/KNOWN_FAILURE"))"
            xfail=$((xfail + 1))
        else
            echo "FAIL   $name"
            cat "$work/diff.txt"
            fail=$((fail + 1))
        fi
    fi
    cleanup
done

if [ $update -eq 1 ]; then
    echo "golden: $updated updated, $fail errors"
    [ $fail -eq 0 ]
    exit
fi

echo "golden: $pass passed, $fail failed, $xfail known failures, $xpass unexpected passes"
[ $fail -eq 0 ] && [ $xpass -eq 0 ]
