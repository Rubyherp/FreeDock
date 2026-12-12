.PHONY: bundle run test test-reliability ci clean release format lint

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

# What CI gates on. Run this before pushing; it is the same pair of checks the
# `main protection` ruleset requires.
ci: lint test

release:
	./scripts/build.sh --release $(if $(VERSION),--version $(VERSION)) $(if $(BUILD),--build $(BUILD))

clean:
	swift package clean
	rm -rf build/

format:
	swift format format --in-place --recursive Sources Tests

lint:
	swift format lint --recursive --strict Sources Tests
