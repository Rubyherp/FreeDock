# Contributing to FreeDock

Thanks for your interest in improving FreeDock.

## Quick Start

1. Create a branch from `main` (`fix/…`, `feat/…`, `perf/…`, `ci/…`).
2. Build locally:

```bash
make run
```

3. Run the same gates CI runs, before opening a PR:

```bash
make lint   # swift format lint --recursive --strict Sources Tests
make ci     # lint + whitespace + test
```

## What CI checks

Every pull request runs two required checks — `Lint` and `Test` — and `main`
cannot be pushed to directly, force-pushed, or deleted (see
[`main protection`](.github/ruleset-main.json)). A PR also runs an advisory
`Intel build` job on `macos-15-intel`, and the `Test` job uploads a coverage
report artifact (neither is required). `Package` additionally builds and
validates the universal app bundle, but only on `main` and on `v*` tags, because
that build is the slowest step and a pull request does not need a release artifact.

The suite is fast (368 tests, well under a second). If it feels slow, the build
is the cost, not the tests.

## Pull Request Guidelines

- Keep changes focused and small when possible. Review quality falls off sharply
  past roughly 400 changed lines; a 200–400 line diff is the comfortable size.
  Split a large change into reviewable branches rather than one sprawling PR.
- Include a clear title and description of what changed and why.
- Add or update tests when behavior changes.
- Update docs when user-facing behavior or setup changes.

## Commit Messages

Use concise, descriptive commit messages. Common prefixes in this repo include:

- `feat:` for new features
- `fix:` for bug fixes
- `perf:` for behaviour-identical speed work
- `ci:` for workflow changes
- `chore:` for maintenance or docs/config updates

## Releases (maintainers)

Version and build number are not edited by hand. They come from the tag:

```bash
# rehearse the whole pipeline without publishing
gh workflow run release.yml -f version=1.2.3 -f dry_run=true

# publish
git tag v1.2.3 && git push origin v1.2.3
```

`release.yml` derives `CFBundleShortVersionString` from the tag (minus the `v`),
uses the workflow run number as `CFBundleVersion`, refuses to publish a tag that
is not an ancestor of `main`, and creates the GitHub release from the packaged
DMG, zip and `SHA256SUMS.txt`. Releases are immutable once published.

Signing is optional but matters: without Developer ID credentials the bundle is
ad-hoc signed, and Gatekeeper refuses to launch a copy downloaded from a browser
(macOS 15 and later). A locally built copy carries no quarantine flag and runs
normally. The workflow skips signing and notarization steps when the
secrets are absent, so a credential-free run still exercises everything else.

## Reporting Bugs

Please use the Bug Report issue template and include:

- macOS version
- FreeDock version or commit SHA
- exact reproduction steps
- expected behavior vs actual behavior

## Code of Conduct

By participating, you agree to follow `CODE_OF_CONDUCT.md`.
