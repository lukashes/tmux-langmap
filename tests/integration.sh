#!/bin/sh
# End-to-end test against an isolated tmux server: mirrors are created,
# user bindings survive, re-running is idempotent, state is recorded.
set -eu

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(dirname "$TESTS_DIR")
SOCK="tkeys-it-$$"

T() { tmux -L "$SOCK" "$@"; }
cleanup() { T kill-server 2>/dev/null || true; }
trap cleanup EXIT INT TERM

fail() { echo "FAIL: $1"; exit 1; }

# full list-keys line for a key in a table, empty if unbound.
# macOS awk == compares via locale collation (all Cyrillic letters equal);
# array membership is byte-exact, so lookup goes through seen[].
cmd_of() {
    T list-keys -T "$1" 2>/dev/null \
        | awk -v k="$2" '{ seen[($2 == "-r") ? $5 : $4] = $0 } END { if (k in seen) print seen[k] }'
}

T -f /dev/null new-session -d
T bind-key -T prefix с display-message custom-binding

# run-shell sets $TMUX, so mirror.sh talks to this test server
T run-shell "$ROOT/scripts/mirror.sh"

case $(cmd_of prefix ч) in *kill-pane*) ;; *) fail "prefix ч should mirror x (kill-pane)";; esac
case $(cmd_of prefix х) in *copy-mode*) ;; *) fail "prefix х should mirror [ (copy-mode)";; esac
case $(cmd_of prefix Э) in *split-window*) ;; *) fail "prefix Э should mirror \" (split-window)";; esac
case $(cmd_of prefix C-и) in *send-prefix*) ;; *) fail "prefix C-и should mirror C-b";; esac
case $(cmd_of copy-mode-vi о) in *cursor-down*) ;; *) fail "copy-mode-vi о should mirror j";; esac
case $(cmd_of prefix с) in *custom-binding*) ;; *) fail "user binding с was clobbered";; esac
[ -z "$(cmd_of prefix ю)" ] && fail "prefix ю should mirror . (move-window)"

count1=$(T list-keys -T prefix | grep -c '')
T run-shell "$ROOT/scripts/mirror.sh"
count2=$(T list-keys -T prefix | grep -c '')
[ "$count1" = "$count2" ] || fail "rerun changed binding count ($count1 -> $count2)"
case $(cmd_of prefix с) in *custom-binding*) ;; *) fail "user binding с lost after rerun";; esac

state=$(T show-option -gqv @langmap-state-prefix)
case " $state " in *" ч "*) ;; *) fail "state option missing ч";; esac
case " $state " in *" с "*) fail "state must not contain the user's own с";; *) ;; esac

echo "ok: integration"
