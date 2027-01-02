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

Use the Swift Testing summary at the end of the run for the current test count.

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

Build and verify a universal test image locally with `make local-dmg VERSION=1.0.0 BUILD=1`.
It writes `build/FreeDock-1.0.0-local-test.dmg` with the ad-hoc signed app and an
Applications shortcut. Use it for local testing only.

Manual runs of the [release workflow](.github/workflows/release.yml) never publish.
Rehearse packaging without Apple credentials or test signing after configuration.

```bash
gh workflow run release.yml -f version=1.0.0 -f dry_run=true
```

### Publish and update Homebrew

From a clean, tested `main` checkout synced with `origin/main`, run the following
with a new, higher version. Use a Mac with Git, Ruby, and a current GitHub CLI
authenticated as a maintainer. Keep the command running through both CI runs.

```bash
./scripts/publish.sh 1.0.1
```

The command pushes the version tag, waits for GitHub Actions to publish, then
downloads the DMG and checks its workflow attestation and SHA-256. It opens a
cask-only PR, waits for checks, merges the verified commit and syncs local
`main`. A tag pushed by hand only publishes the release. The local command
uses your GitHub login for the PR because the repository workflow token
cannot open PRs. No extra GitHub secrets are needed.

If interrupted, check the release and PR on GitHub. Re-run the same command
to resume an existing tag or published release. Resolve failed workflows or
incomplete drafts before retrying. Never move an existing release tag.

### Signing and verification

With no Apple credentials configured, the workflow publishes an ad-hoc signed
universal app. The release notes disclose that macOS may block first launch.
The workflow mounts the final DMG, checks the app signature, architectures,
version and build, and publishes the DMG, ZIP, checksums and build provenance.
Published tags and assets are immutable. Use a new version for each release.

For optional Developer ID signing and notarization, configure **all** of the
following settings. Partial configuration fails the build. Keep the private
key and passwords out of the repository and workflow logs.

| Setting | Value |
| --- | --- |
| Variable `DEVELOPER_ID_APPLICATION` | Full Developer ID Application identity matching the signing certificate |
| Secrets `BUILD_CERTIFICATE_BASE64`, `BUILD_CERTIFICATE_PASSWORD` | Base64-encoded PKCS#12 certificate and private key, and the export password |
| Secret `KEYCHAIN_PASSWORD` | Password for the temporary signing keychain |
| Secrets `APPLE_ID`, `APPLE_TEAM_ID`, `APPLE_APP_SPECIFIC_PASSWORD` | Apple account, team ID and app-specific password for notarization |

Rehearse after adding credentials. Both the app and disk image must pass
notarization, stapling and Gatekeeper assessment in this mode.

## Reporting Bugs

Please use the Bug Report issue template and include:

- macOS version
- FreeDock version or commit SHA
- exact reproduction steps
- expected behavior vs actual behavior

## Code of Conduct

By participating, you agree to follow `CODE_OF_CONDUCT.md`.
