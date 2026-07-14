#!/bin/sh
# Mirror Latin key bindings onto their Cyrillic layout equivalents.
# Safe to re-run: mirrors created by a previous run are recorded in
# @langmap-state-<table> and unbound before re-scanning, so a config
# reload never duplicates bindings or leaves stale ones.
set -eu

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
PLUGIN_DIR=$(dirname "$SCRIPT_DIR")

get_opt() {
    val=$(tmux show-option -gqv "$1")
    if [ -n "$val" ]; then printf '%s\n' "$val"; else printf '%s\n' "$2"; fi
}

layouts=$(get_opt '@langmap-layouts' 'ru-pc ru-mac' | tr ',' ' ')
tables=$(get_opt '@langmap-tables' 'prefix copy-mode copy-mode-vi' | tr ',' ' ')

maps=''
for name in $layouts; do
    case $name in
        /*) file=$name ;;
        *)  file="$PLUGIN_DIR/layouts/$name.map" ;;
    esac
    if [ -f "$file" ]; then
        maps="$maps $file"
    else
        tmux display-message "tmux-langmap: unknown layout '$name'"
    fi
done
[ -n "$maps" ] || exit 0

for table in $tables; do
    state_opt="@langmap-state-$table"

    for key in $(tmux show-option -gqv "$state_opt"); do
        # a bare ; argument separates tmux commands
        [ "$key" = ';' ] && key='\;'
        tmux unbind-key -T "$table" "$key" 2>/dev/null || true
    done

    gen=$(mktemp "${TMPDIR:-/tmp}/tmux-langmap.XXXXXX")
    tmux list-keys -T "$table" 2>/dev/null \
        | awk -v maps="$maps" -f "$SCRIPT_DIR/mirror.awk" > "$gen"

    if [ -s "$gen" ]; then
        tmux source-file "$gen" || true
        created=$(awk '{ k = ($2 == "-r") ? $5 : $4; printf "%s ", substr(k, 2, length(k) - 2) }' "$gen")
        tmux set-option -g "$state_opt" "$created"
    else
        tmux set-option -gqu "$state_opt"
    fi
    rm -f "$gen"
done
