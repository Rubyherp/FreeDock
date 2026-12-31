# FreeDock user guide

[← Back to FreeDock](../README.md)

## Features in detail

**Docks.** Unlimited horizontal or vertical docks; per-dock resize, magnification, snap and auto-hide, plus one app-wide position lock; positions restored after a display reconnects; overflow scrolling on small screens.

**Content.** Pin applications, documents, folders, separators, smart stacks and Trash; an optional, append-only import from the macOS Dock covers pinned apps, folders and stacks (Preferences → Content); reorder within a dock or drag between docks (hold Option to copy); browse folder stacks in grid or list, drill in with Return and back out with `⌘←`; drop Finder files onto an app or Trash. Hovering a preview card shows Minimize and Close buttons; middle-clicking a card closes that window.

**Profiles and navigation.** Separate profiles for work, focus or a single project; switch by menu, global shortcut, active app or connected display; Quick Launch (`⌘⇧Space`) searches the nearest dock from the keyboard; export or import a whole configuration or one profile.

**Native behaviour.** Running indicators and optional recent/running apps; native context menus everywhere; Reduce Motion, Increased Contrast, VoiceOver, and full keyboard navigation in Settings, Quick Launch and menus respected; optional launch at login.

**Reliability.** Atomic saves to `~/.config/freedock.json` with three rotating recovery generations and automatic recovery from a damaged file; session undo for destructive dock, profile, theme, history and item actions; regression tests for hide/reveal, resizing, reordering, Trash and multi-display recovery.

Launch at login requires macOS 13 or later.

## Build and development commands

The app targets macOS 12 or later on Apple Silicon and Intel. CI builds and tests on macOS 15; older systems are not exercised by the current CI. Building locally also requires a Mac that can run a Swift 6 toolchain. `Package.swift` declares Swift tools 6.0 and has no third-party dependencies.

| Command | What it does |
| --- | --- |
| `make run` | Build `build/FreeDock.app`, quit any running copy, launch it |
| `make bundle` | Build the bundle without launching (always stamps 1.0.0 / build 1) |
| `make release` | Universal, optimised, ad-hoc signed; `VERSION=` and `BUILD=` stamp it |
| `make local-dmg` | Build and verify a universal test DMG in `build/` with an ad-hoc signed app |
| `make test` | Full Swift Testing suite |
| `make test-reliability` | The 4 high-risk interaction tests: hide/reveal, resize anchoring, reorder + Trash, display reconnect |
| `make lint` / `make format` | Check / apply the `swift format` rules (2 spaces, 100 columns) |
| `make ci` | `lint` + `whitespace` + `test` — the same three gates the `main` ruleset requires |
| `make clean` | Remove build output |

`make whitespace` checks the diff against `origin/main`'s merge base, as CI does.

Use the Swift Testing summary for test results; an XCTest “Executed 0 tests” line is expected. Test counts change as the suite grows.

`make run` builds for the host architecture, quits a running copy, and opens the bundle. To stamp a universal release build:

```bash
make release VERSION=1.0.0 BUILD=1
```

Use the app bundle rather than `swift run`: the bare executable lacks the bundle metadata that makes FreeDock a menu-bar agent.

### Installing with Homebrew

[Formula/freedock.rb](../Formula/freedock.rb) builds an optimised host-architecture release bundle from source using `./scripts/build.sh --release --host-arch --disable-sandbox` and installs `FreeDock.app` alongside a `freedock` launcher script:

```bash
brew tap Rubyherp/freedock https://github.com/Rubyherp/FreeDock.git
brew install --HEAD Rubyherp/freedock/freedock
```

To pull newer commits later, run `brew upgrade --fetch-HEAD freedock`. If you copied `FreeDock.app` into `/Applications`, copy it again after upgrading.

## Configuration and recovery

Profiles, docks, themes, shortcuts and automation live in `~/.config/freedock.json` (format 11, which reads older files). Recent files and applications live in the separate `~/.config/freedock.history.json`. Custom item artwork is deduplicated by SHA-256 in `~/.config/freedock.icons/` and embedded in exports, so a profile stays portable.

Before overwriting a changed, valid configuration FreeDock rotates `freedock.json.bak`, `.bak.1` and `.bak.2`. A damaged primary file is replaced from the newest valid generation, and **Settings → Backups** offers “Restore last working configuration” — the older two generations are files you can copy back by hand.

> Two more files can sit beside the configuration: `freedock.json.lock`, an advisory lock that stops two running copies racing on a save, and `freedock.json.corrupt-<timestamp>`, a copy of a primary that failed to decode (written before recovery replaces it). Corrupt copies are never pruned automatically — delete them once you no longer need them.

Pinned files and folders use bookmarks, so they follow Finder renames and moves. Dropping onto a folder or Downloads stack moves the file in, Option copies, and an existing destination file is never overwritten.

### Sharing an export

In **Settings → Backups**, export one profile or the entire configuration. Both leave out recent files and recently used apps. Importing a configuration keeps this Mac’s recent activity, even when an older export includes history.

Review the JSON before sharing it. Pinned file and folder paths, Finder bookmarks, profile names, custom artwork and automation rules can identify you or your projects. Older exports may also contain activity history. Create a fresh export before sharing.

Configuration and profile files have a **16 MiB** limit, including embedded artwork. If an export exceeds the limit, FreeDock leaves the destination untouched. Export profiles separately or reduce the number of custom icons. Older builds may reject files larger than 5 MiB.

## Signing and permissions

Local builds are ad-hoc signed. Rebuilding can change the signature and require Accessibility or Screen Recording access to be granted again in System Settings. The launcher itself needs neither permission.

There are currently no published binary releases. A downloaded app that is not signed with Developer ID and notarized can be blocked by Gatekeeper. Building from source (directly or via the Homebrew formula) is the current installation route.

The [release workflow](../.github/workflows/release.yml) supports Developer ID signing, notarization, stapling, DMG/ZIP packaging and SHA-256 checksums when the maintainer configures the required credentials. Manual rehearsals can run without Apple credentials. Public releases require signing and notarization of both the app and the disk image. See [Contributing](../CONTRIBUTING.md#releases-maintainers) for release maintenance.

## Project and troubleshooting resources

- [Report a bug](https://github.com/Rubyherp/FreeDock/issues/new/choose), including your macOS version, FreeDock version or commit, and steps to reproduce.
- [Roadmap](ROADMAP.md) for the current foundation and planned quality work.
- [Performance instrumentation](PERFORMANCE.md) for profiling dock interactions.
- [Contributing](../CONTRIBUTING.md), [Code of Conduct](../CODE_OF_CONDUCT.md) and [security reporting](../SECURITY.md).
