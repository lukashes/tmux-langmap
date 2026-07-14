# Transform `tmux list-keys -T <table>` output into bind-key lines that
# mirror each Latin key onto its Cyrillic layout equivalent.
# Map files are passed via -v maps="file1 file2 ..." (see layouts/*.map).
# POSIX awk only: BSD awk on macOS is the reference interpreter.
#
# WARNING: never compare possibly-Cyrillic strings with == here. macOS awk
# (20200816) compares strings via locale collation, where all Cyrillic
# letters are equal to each other ("с" == "ч" is true under en_US.UTF-8).
# Array membership and index() are byte-exact; use those instead.

BEGIN {
    nfiles = split(maps, files, " ")
    for (i = 1; i <= nfiles; i++) {
        while ((getline line < files[i]) > 0) {
            if (line == "" || substr(line, 1, 2) == "##") continue
            if (split(line, pair, "\t") < 2) continue
            us = pair[1]; ru = pair[2]
            # identity pairs need no filtering: the source key is always in
            # bound[], so the mirror is skipped as a collision
            # a source char may get different targets from different layouts;
            # keep all of them, space-separated
            if (!(us in map)) map[us] = ru
            else if (index(" " map[us] " ", " " ru " ") == 0) map[us] = map[us] " " ru
        }
        close(files[i])
    }
}

{
    lines[NR] = $0
    if (parse($0)) bound[KEY] = 1
}

END {
    for (i = 1; i <= NR; i++) {
        if (!parse(lines[i])) continue
        mods = ""
        base = KEY
        while (length(base) > 2 && \
               (substr(base, 1, 2) == "C-" || substr(base, 1, 2) == "M-" || \
                substr(base, 1, 2) == "S-")) {
            mods = mods substr(base, 1, 2)
            base = substr(base, 3)
        }
        if (!(base in map)) continue
        n = split(map[base], targets, " ")
        for (t = 1; t <= n; t++) {
            newkey = mods targets[t]
            if (newkey in bound) continue
            bound[newkey] = 1
            print "bind-key" REPEAT " -T " TABLE " " quote(newkey) " " CMD
        }
    }
}

# Parse one list-keys line: bind-key [-r] -T <table> <key> <command...>
# Sets REPEAT, TABLE, KEY (unescaped), CMD (verbatim). Returns 1 on success.
# CMD is taken as a raw substring of the line: re-joining split fields would
# collapse whitespace inside quoted command arguments.
function parse(line,    pos, rest) {
    if (!match(line, /^bind-key[ \t]+/)) return 0
    pos = RLENGTH + 1
    REPEAT = ""
    if (match(substr(line, pos), /^-r[ \t]+/)) {
        REPEAT = " -r"
        pos += RLENGTH
    }
    if (!match(substr(line, pos), /^-T[ \t]+/)) return 0
    pos += RLENGTH
    rest = substr(line, pos)
    if (!match(rest, /^[^ \t]+/)) return 0
    TABLE = substr(rest, 1, RLENGTH)
    pos += RLENGTH
    if (!match(substr(line, pos), /^[ \t]+/)) return 0
    pos += RLENGTH
    rest = substr(line, pos)
    if (!match(rest, /^[^ \t]+/)) return 0
    KEY = unescape(substr(rest, 1, RLENGTH))
    pos += RLENGTH
    CMD = substr(line, pos)
    sub(/^[ \t]+/, "", CMD)
    if (CMD == "") return 0
    return 1
}

# list-keys escapes special keys as \" \# \$ \% \' \; \~ (3.6a) or quotes
# them as 'x' / "x" (older versions)
function unescape(k,    q) {
    if (substr(k, 1, 1) == "\\" && length(k) >= 2) return substr(k, 2)
    q = substr(k, 1, 1)
    if ((q == "'" || q == "\"") && length(k) >= 3 && substr(k, length(k), 1) == q)
        return substr(k, 2, length(k) - 2)
    return k
}

# always quote the emitted key: keeps ASCII targets like ; . " safe in config
# syntax and makes the key token trivially extractable for state tracking
function quote(k) {
    if (index(k, "'") > 0) return "\"" k "\""
    return "'" k "'"
}
