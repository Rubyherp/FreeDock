<p align="center">
  <img src="docs/logo.png" width="96" alt="FreeDock app icon">
</p>

<h1 align="center">FreeDock</h1>

<p align="center">
  <strong>More than one dock. Independent docks, switchable profiles, folder stacks and window previews — free, MIT-licensed, no account.</strong>
</p>

<p align="center">
  <a href="https://github.com/Rubyherp/FreeDock/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/Rubyherp/FreeDock/ci.yml?branch=main&label=CI" alt="CI status"></a>
  <img src="https://img.shields.io/badge/macOS-12%2B-blue" alt="macOS 12 or later">
  <img src="https://img.shields.io/badge/Swift-6.0-orange" alt="Requires a Swift 6 toolchain">
  <img src="https://img.shields.io/badge/universal-Apple%20Silicon%20%7C%20Intel-lightgrey" alt="Apple Silicon and Intel">
  <img src="https://img.shields.io/badge/license-MIT-green" alt="MIT License">
</p>

<p align="center">
  <img src="docs/showcase-multiple-docks.png" width="880" alt="FreeDock running a horizontal dock along the bottom of the screen and a vertical dock on the left edge at the same time">
</p>

## Install

There is no prebuilt download — FreeDock is ad-hoc signed, and macOS refuses to launch a quarantined ad-hoc app. Build it locally: `make bundle` takes about 15 seconds from cold on an M-series Mac, so the clone is the slow part.

```bash
git clone https://github.com/Rubyherp/FreeDock.git
cd FreeDock
make run
```

`make run` builds `build/FreeDock.app` for your Mac's architecture, quits any running copy and opens it. For a universal, version-stamped build:

```bash
make release VERSION=1.0.0 BUILD=1   # Apple Silicon + Intel, optimised, ad-hoc signed
```

`swift run` is not a substitute: it launches the bare executable without the bundle metadata that makes FreeDock a menu-bar agent. [Why there is no download](#why-there-is-no-download) has the longer explanation.

## What you get

- **Docks that fit the workspace** — any number of docks on any display, horizontal or vertical, each with its own size, magnification, opacity, blur and auto-hide behaviour.
- **Profiles that change everything at once** — Work, Focus, Personal or one per project, switched by hand, by global shortcut, when an app becomes active, or when a display connects.
- **More than a launcher** — folder and smart stacks, Recent Files and Downloads, live window previews, keyboard Quick Launch search, and undo for destructive actions.

<p align="center">
  <img src="docs/showcase-preferences.png" width="920" alt="FreeDock Settings: a flat sidebar listing the Workday profile, its two docks and eight settings panes, beside a live preview of the selected dock with glass, light and dark appearance options">
</p>

## Preview

**Appearance you can dial in per dock.** Glass, light or dark; opacity, blur, corner radius, shadow and icon size; reusable themes that carry a look between docks without touching their contents. Every setting is searchable from the field at the top of the sidebar.

**Window switching across the whole workspace.** Preview an app's windows across displays and Spaces, then close or minimise from the hover controls.

<p align="center">
  <img src="docs/showcase-window-switcher.png" width="880" alt="FreeDock window switcher showing live window previews of a browser beside a vertical dock">
</p>

**Native actions, real files, live stacks.** Right-click a dock item for its window, file, icon and rename actions; the add menu takes files, folders, separators and stack shortcuts — Recent Files and Downloads among them.

<p align="center">
  <img src="docs/showcase-app-actions.png" width="420" alt="FreeDock application context menu with window, file, icon, rename and removal actions">
  &nbsp;&nbsp;
  <img src="docs/showcase-smart-stacks.png" width="420" alt="FreeDock menu for adding files, folders, separators, Recent Files and Downloads stacks">
</p>

**Everything reachable from the menu bar.** Switch profiles, open Quick Launch, show or hide docks, lock their positions, undo, and get to Settings without hunting for a window.

## FreeDock and the macOS Dock

| | macOS Dock | FreeDock |
| --- | --- | --- |
| How many | One arrangement, mirrored on every display | Any number, each with its own items |
| Where | Bottom, left or right — the same for all | Horizontal or vertical, per dock |
| Organising | One arrangement, changed by hand | Profiles, switched by shortcut, app or display |
| Contents | Apps, files, folders, Trash | Also separators, smart stacks, Recent Files, Downloads |
| Windows | App-level window list | Per-window previews across Spaces and displays |
| Appearance | Icon size, magnification, position and minimise effect, set system-wide | Per dock: glass/light/dark, opacity, blur, corners, shadow, themes |

The built-in Dock is a fine dock. FreeDock is for people who want a second one — or six.

## Features

**Docks.** Unlimited horizontal or vertical docks; per-dock resize, magnification, snap and auto-hide, plus one app-wide position lock; positions restored after a display reconnects; overflow scrolling on small screens.

**Content.** Pin applications, documents, folders, separators, smart stacks and Trash; reorder within a dock or drag between docks (hold Option to copy); browse folder stacks in grid or list, drill in with Return and back out with `⌘←`; drop Finder files onto an app or Trash.

**Profiles and navigation.** Separate profiles for work, focus or a single project; switch by menu, global shortcut, active app or connected display; Quick Launch (`⌘⇧Space`) searches the nearest dock from the keyboard; export or import a whole configuration or one profile.

**Native behaviour.** Running indicators and optional recent/running apps; native context menus everywhere; Reduce Motion, Increased Contrast, VoiceOver and full keyboard navigation respected; optional launch at login.

**Reliability.** Atomic saves to `~/.config/freedock.json` with three rotating recovery generations and automatic recovery from a damaged file; session undo for destructive dock, profile, theme, history and item actions; regression tests for hide/reveal, resizing, reordering, Trash and multi-display recovery.

## Getting started

1. Launch FreeDock and click its grid icon in the menu bar.
2. Choose **New Dock → Horizontal** or **Vertical**.
3. Drag applications, files and folders in from Finder.
4. Right-click items for window, file, icon and removal actions.
5. Open **Settings** to set up profiles, displays, appearance, shortcuts, automation, backups and permissions.
6. Use **Lock Dock Positions** once the layout is right; the lock survives restarts.

The welcome guide appears on first launch and can be reopened from the menu.

## Requirements and commands

| Requirement | Detail |
| --- | --- |
| macOS | 12.0 is the deployment target. Day-to-day development and CI run on macOS 15 (Sequoia), so that is the version actually exercised — 12 and 13 are supported but not tested here. |
| Toolchain | A **Swift 6** toolchain: `Package.swift` declares `swift-tools-version: 6.0`, and `make lint` needs `swift format`. No script invokes `xcodebuild`, so the Command Line Tools are enough. |
| Hardware | Apple Silicon or Intel. `make run` and `make bundle` build for the host; only `make release` produces a universal binary. |

| Command | What it does |
| --- | --- |
| `make run` | Build `build/FreeDock.app`, quit any running copy, launch it |
| `make bundle` | Build the bundle without launching (always stamps 1.0.0 / build 1) |
| `make release` | Universal, optimised, ad-hoc signed; `VERSION=` and `BUILD=` stamp it |
| `make test` | Full suite — 368 tests in 42 suites, Swift Testing |
| `make test-reliability` | The 4 high-risk interaction tests: hide/reveal, resize anchoring, reorder + Trash, display reconnect |
| `make lint` / `make format` | Check / apply the `swift format` rules (2 spaces, 100 columns) |
| `make ci` | `lint` + `test` — the same pair the `main` ruleset requires |
| `make clean` | Remove build output |

`make test` also prints an XCTest line saying `Executed 0 tests`. That is expected: every test is Swift Testing, and its own summary reports the 368.

## Permissions and privacy

FreeDock works as a launcher without any optional macOS permission.

| Permission | Used for | Required? |
| --- | --- | --- |
| Accessibility | Discovering and focusing application windows | Only for window switching |
| Screen Recording | Live window thumbnails | No — title and app-icon cards still work |

Window discovery and focus happen locally; thumbnails live in a small memory cache and are never written to disk. Recent Files records only documents opened through FreeDock, keeps 50 by default (hard-capped at 100) and can be cleared.

There is no networking code in the app: no analytics, telemetry, ads, accounts or paywalls.

## Configuration and recovery

Profiles, docks, themes, shortcuts and automation live in `~/.config/freedock.json` (format 11, which reads older files). Recent files and applications live in the separate `~/.config/freedock.history.json`. Custom item artwork is deduplicated by SHA-256 in `~/.config/freedock.icons/` and embedded in exports, so a profile stays portable.

Before overwriting a changed, valid configuration FreeDock rotates `freedock.json.bak`, `.bak.1` and `.bak.2`. A damaged primary file is replaced from the newest valid generation, and **Settings → Backups** offers “Restore last working configuration” — the older two generations are files you can copy back by hand.

Pinned files and folders use bookmarks, so they follow Finder renames and moves. Dropping onto a folder or Downloads stack moves the file in, Option copies, and an existing destination file is never overwritten.

## Why there is no download

Builds are ad-hoc signed because the project does not use a paid Apple Developer account. Two consequences, both handled:

- **Permissions can reset per build.** Accessibility and Screen Recording grants are keyed to the binary's signature, so a rebuild may need the toggle flipped again.
- **A downloaded ad-hoc build is refused on first launch.** Gatekeeper blocks a quarantined ad-hoc-signed app: macOS shows "Apple could not verify … is free of malware" with no Open button, and the only workaround is an `xattr -dr com.apple.quarantine /Applications/FreeDock.app` command. A locally built copy carries no quarantine flag and runs normally. No installer should ask you to bypass a Gatekeeper check to try it, which is why installation here is a build.

A signed, notarised release only needs a Developer ID: `.github/workflows/release.yml` already handles signing, notarisation, stapling and packaging (`FreeDock-<version>.dmg`, `.zip`, `SHA256SUMS.txt`) and skips those steps when no credentials are present. None of this touches the source or the MIT licence.

## Project status

Actively developed. The dock, profile, organisation, window-switching, appearance, backup and accessibility features are implemented and covered by automated tests. [docs/ROADMAP.md](docs/ROADMAP.md) lists planned work and where help is welcome; [docs/PERFORMANCE.md](docs/PERFORMANCE.md) explains the built-in performance instrumentation.

## Contributing

Bug reports, design feedback, documentation and focused feature proposals are all welcome — start with [CONTRIBUTING.md](CONTRIBUTING.md) and the [Code of Conduct](CODE_OF_CONDUCT.md). For security issues please follow [SECURITY.md](SECURITY.md) rather than opening a public issue.

`main` is protected: changes land through a pull request with green `Lint` and `Test`, so running `make ci` before pushing saves a round trip. One caveat — CI's Lint job also gates whitespace against the merge base, which `make ci` does not check, so a clean local run can still stop there.

## Support the project

FreeDock is MIT-licensed and every feature is free. If it earns a place in your dock and you would like to support its development and the maintainer's studies:

<p align="center">
  <a href="https://www.buymeacoffee.com/thksalot"><strong>Buy me a coffee</strong></a>
  &nbsp;·&nbsp;
  <a href="https://www.buymeacoffee.com/thksalot"><img src="docs/qr-code.png" width="110" alt="Buy Me a Coffee QR code"></a>
</p>

## License

[MIT](LICENSE) — Copyright (c) 2026 Rubyherp.

FreeDock is written in SwiftUI and AppKit with no third-party dependencies.
