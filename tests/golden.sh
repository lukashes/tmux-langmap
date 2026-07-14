#!/bin/sh
# Run mirror.awk over captured list-keys fixtures and diff against expected
# output. Pure text transform, no tmux server needed.
set -eu

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(dirname "$TESTS_DIR")
maps="$ROOT/layouts/ru-pc.map $ROOT/layouts/ru-mac.map"

status=0
for fx in "$TESTS_DIR"/fixtures/*.in; do
    name=$(basename "$fx" .in)
    out=$(mktemp "${TMPDIR:-/tmp}/tmux-langmap-test.XXXXXX")
    awk -v maps="$maps" -f "$ROOT/scripts/mirror.awk" "$fx" > "$out"
    if diff -u "$TESTS_DIR/fixtures/$name.expected" "$out"; then
        echo "ok: $name"
    else
        echo "FAIL: $name"
        status=1
    fi
    rm -f "$out"
done
exit $status
