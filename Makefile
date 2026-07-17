.POSIX:
.PHONY: test test-golden test-integration test-maptool apply fixtures lint layout list-layouts

BASE = ABC

test: test-golden test-integration test-maptool

test-golden:
	tests/golden.sh

test-integration:
	tests/integration.sh

test-maptool:
	tests/maptool.sh

# generate a layout map from macOS layout data, e.g.:
#   make layout LAYOUT=Ukrainian            -> layouts/ukrainian.map
#   make layout LAYOUT=Greek OUT=layouts/el.map
list-layouts:
	python3 tools/dump_layout.py --list

layout:
	@[ -n "$(LAYOUT)" ] || { echo 'usage: make layout LAYOUT=<name from list-layouts> [BASE=ABC] [OUT=layouts/<name>.map]'; exit 1; }
	@out='$(OUT)'; \
	[ -n "$$out" ] || out="layouts/$$(printf '%s' '$(LAYOUT)' | sed 's/.*\.//' | tr '[:upper:]' '[:lower:]').map"; \
	python3 tools/dump_layout.py --map '$(BASE)' '$(LAYOUT)' > "$$out" && echo "wrote $$out"

# apply mirrors to the running tmux server (same as reloading the config)
apply:
	scripts/mirror.sh

# re-capture list-keys fixtures from a clean tmux server and regenerate the
# expected outputs; review the diff before committing
fixtures:
	-@tmux -L langmap-fixture kill-server 2>/dev/null
	tmux -L langmap-fixture -f /dev/null new-session -d
	tmux -L langmap-fixture list-keys -T prefix > tests/fixtures/prefix.in; \
	tmux -L langmap-fixture list-keys -T copy-mode-vi > tests/fixtures/copy-mode-vi.in; \
	tmux -L langmap-fixture kill-server
	for t in prefix copy-mode-vi; do \
		awk -v maps="layouts/ru-pc.map layouts/ru-mac.map" -f scripts/mirror.awk \
			tests/fixtures/$$t.in > tests/fixtures/$$t.expected; \
	done

lint:
	shellcheck langmap.tmux scripts/mirror.sh tests/golden.sh tests/integration.sh tests/maptool.sh
