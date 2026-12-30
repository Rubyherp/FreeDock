.PHONY: bundle run test test-reliability ci clean release local-dmg format lint whitespace

bundle:
	./scripts/build.sh

run: bundle
	@killall FreeDock >/dev/null 2>&1 || true
	@sleep 0.5
	@open -n "$(CURDIR)/build/FreeDock.app"

test:
	swift test

test-reliability:
	swift test --filter ReliabilityInteractionTests

# What CI gates on. Run this before pushing; it is the same three checks the
# `main protection` ruleset requires.
ci: lint whitespace test

release:
	./scripts/build.sh --release $(if $(VERSION),--version $(VERSION)) $(if $(BUILD),--build $(BUILD))

local-dmg: release
	./scripts/package_dmg.sh --local-test

clean:
	swift package clean
	rm -rf build/

format:
	swift format format --in-place --recursive Sources Tests

lint:
	swift format lint --recursive --strict Sources Tests

# Same diff-against-the-merge-base check the Lint job runs.
whitespace:
	@base=$$(git merge-base origin/main HEAD 2>/dev/null || git rev-parse HEAD); \
	git diff --check "$$base" HEAD
