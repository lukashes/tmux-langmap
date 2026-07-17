#!/bin/sh
# Verify that dump_layout.py --map regenerates the shipped layout maps from
# the live macOS layout data. Guards both the tool and the committed maps.
# Ordering differs (tool emits in keycode order), so compare sorted data lines.
set -eu

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(dirname "$TESTS_DIR")

if [ "$(uname)" != "Darwin" ]; then
    echo "skip: maptool (needs macOS keyboard layout data)"
    exit 0
fi

check() {
    gen=$(mktemp "${TMPDIR:-/tmp}/langmap-maptool.XXXXXX")
    shipped=$(mktemp "${TMPDIR:-/tmp}/langmap-maptool.XXXXXX")
    python3 "$ROOT/tools/dump_layout.py" --map ABC "$2" \
        | grep -v '^##' | LC_ALL=C sort > "$gen"
    grep -v '^##' "$ROOT/layouts/$1.map" | LC_ALL=C sort > "$shipped"
    if diff -u "$shipped" "$gen"; then
        echo "ok: maptool $1"
    else
        echo "FAIL: maptool $1 (generated map differs from shipped)"
        rm -f "$gen" "$shipped"
        exit 1
    fi
    rm -f "$gen" "$shipped"
}

check ru-pc RussianWin
check ru-mac Russian
