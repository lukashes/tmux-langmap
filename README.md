# tmux-langmap

[![CI](https://github.com/lukashes/tmux-langmap/actions/workflows/ci.yml/badge.svg)](https://github.com/lukashes/tmux-langmap/actions/workflows/ci.yml)

Makes tmux bindings work from a Cyrillic keyboard layout, like Vim's
`langmap` option does for Vim. At load the plugin reads your current
bindings and duplicates each one onto the character the same physical key
produces in a Cyrillic layout: `prefix c` gets a twin `prefix с`, copy-mode
`j` gets `о`, `prefix "` gets `Э`. No more switching to a Latin layout to
control tmux.

Existing bindings are never overwritten, and re-running (e.g. on config
reload) cleans up its own stale mirrors instead of duplicating them.

## Install

With [TPM](https://github.com/tmux-plugins/tpm), add as the last plugin so it
sees keys bound by the plugins before it:

```tmux
set -g @plugin 'lukashes/tmux-langmap'
```

Manual: clone anywhere and add after all other bindings and plugins:

```tmux
run-shell ~/path/to/tmux-langmap/langmap.tmux
```

A layout-independent prefix is recommended (the plugin does not change it):

```tmux
set -g prefix C-Space
```

macOS binds Ctrl+Space to input source switching by default; free it in
System Settings > Keyboard > Keyboard Shortcuts > Input Sources.

## Options

Set before the plugin loads. Defaults:

```tmux
set -g @langmap-layouts 'ru-pc ru-mac'
set -g @langmap-tables  'prefix copy-mode copy-mode-vi'
```

`@langmap-layouts` takes names of files in `layouts/` or absolute paths to
custom `.map` files. Both Russian layouts are applied by default; letter keys
are identical between them, so this needs no configuration.

`@langmap-tables` lists the key tables to mirror. Add `root` if you have
`bind -n` shortcuts.

## Apply

Bindings created after the plugin loaded (a later `bind-key`, a plugin listed
after this one) are not mirrored until you re-apply:

```tmux
run-shell ~/.config/tmux/plugins/tmux-langmap/scripts/mirror.sh
```

Reloading your config re-runs the plugin, which is the same thing.

## What is not mirrored

- Punctuation whose Cyrillic-position character lands on an already bound
  ASCII key. Example on Russian - PC: the physical `/` key produces `.`, and
  `prefix .` already means move-window, so it is left alone.
- Text typed into prompts (`command-prompt`, the choose-tree filter) and
  `display-menu` shortcuts stay layout-dependent.

## Adding a layout

```sh
python3 tools/dump_layout.py --list
python3 tools/dump_layout.py com.apple.keylayout.ABC com.apple.keylayout.Ukrainian
```

Turn the dump into `<us-char><TAB><ru-char>` lines (drop rows where both
columns match), save as `layouts/uk.map`, then set
`@langmap-layouts 'uk'`. See the headers of the shipped maps for the exact
format.

## Development

```sh
make test      # golden (awk transform vs fixtures) + integration (isolated tmux server)
make apply     # apply mirrors to the running tmux server
make fixtures  # re-capture test fixtures from a clean tmux server
make lint      # shellcheck over the shell entry points
```
