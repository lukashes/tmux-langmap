.POSIX:
.PHONY: test test-golden test-integration rescan fixtures lint

test: test-golden test-integration

test-golden:
	tests/golden.sh

test-integration:
	tests/integration.sh

# apply mirrors to the running tmux server (same as reloading the config)
rescan:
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
	shellcheck langmap.tmux scripts/mirror.sh tests/golden.sh tests/integration.sh
