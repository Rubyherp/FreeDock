<p align="center">
  <img src="docs/logo.png" width="112" alt="FreeDock app icon">
</p>

<h1 align="center">FreeDock</h1>

<p align="center">
  <strong>A flexible, native dock for macOS.</strong>
  <br>
  Create multiple docks, organize them into profiles, and make your workspace fit the way you work.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-12%2B-brightgreen" alt="macOS 12 or later">
  <img src="https://img.shields.io/badge/Swift-6.0-orange" alt="Swift 6.0">
  <img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT License">
  <img src="https://img.shields.io/badge/Apple_Silicon_%7C_Intel-supported-blue" alt="Apple Silicon and Intel supported">
</p>

## Support FreeDock

FreeDock is MIT-licensed and every feature remains free. If the project is useful to you, you can support its continued development and the creator’s education.

<p align="center">
  <a href="https://www.buymeacoffee.com/thksalot">
    <img src="docs/qr-code.png" width="150" alt="Buy Me a Coffee QR code">
  </a>
  <br>
  <a href="https://www.buymeacoffee.com/thksalot"><strong>Buy me a coffee</strong></a>
</p>

FreeDock is a free and open-source alternative for people who want more than one macOS Dock. Keep a compact launcher on each display, separate work and personal apps into profiles, pin files and folders beside applications, or build a focused dock for one project.

It is written in SwiftUI and AppKit, stores its configuration locally, and does not require an account or subscription.


<p align="center">
  <img src="docs/showcase-multiple-docks-sanitized.png" width="920" alt="FreeDock running multiple horizontal and vertical docks on macOS">
</p>

<p align="center">
  <a href="#build-from-source"><strong>Build FreeDock</strong></a>
  ·
  <a href="docs/ROADMAP.md"><strong>Roadmap</strong></a>
  ·
  <a href="CONTRIBUTING.md"><strong>Contribute</strong></a>
  ·
  <a href="https://www.buymeacoffee.com/thksalot"><strong>Support the project</strong></a>
</p>


## Preview

### Appearance that adapts per dock

<p align="center">
  <img src="docs/showcase-preferences-sanitized.png" width="920" alt="FreeDock Preferences showing profiles, horizontal and vertical docks, saved themes, glass styles, opacity, blur, corners, shadows, and icon sizing">
</p>

### Window switching across your workspace

<p align="center">
  <img src="docs/showcase-window-switcher-sanitized.png" width="920" alt="FreeDock window switcher showing live Firefox window previews beside a vertical dock">
</p>

### Native controls, files, and smart stacks

<p align="center">
  <img src="docs/showcase-app-actions.png" width="420" alt="FreeDock application context menu with window, file, icon, rename, and removal actions">
  &nbsp;&nbsp;
  <img src="docs/showcase-smart-stacks.png" width="420" alt="FreeDock menu for adding files, folders, separators, Recent Files, and Downloads stacks">
</p>

### Everything within reach from the menu bar

<p align="center">
  <img src="docs/showcase-menu-bar.png" width="420" alt="FreeDock menu-bar controls for profiles, Quick Launch, docks, preferences, undo, position locking, support, and quitting">
</p>

## Highlights

### Docks that fit your workspace

- Create unlimited horizontal or vertical docks.
- Place docks on any connected display and restore their relative position after reconnecting.
- Resize, magnify, lock, snap, and auto-hide each dock independently.
- Customize blur, opacity, spacing, corners, shadows, indicators, and reusable appearance themes.

### More than an app launcher

- Pin applications, documents, folders, separators, smart stacks, and Trash.
- Reorder items within a dock or drag them between docks; hold Option to copy.
- Browse live folder stacks in grid or list layouts, drill into subfolders, and use the back button or `⌘←` to return. Option-click a folder to open it in Finder.
- Navigate folder stacks with the arrow keys or Tab, then press Return to open the selection or Escape to close.
- Scroll overflowing docks to reach every item on smaller displays.
- Add dynamic Recent Files and Downloads stacks.
- Drop Finder files onto compatible applications or Trash.

### Profiles and fast navigation

- Keep separate Work, Focus, Personal, or project-specific dock profiles.
- Switch profiles manually, with global shortcuts, when an app becomes active, or when a display connects.
- Use Quick Launch (`⌘⇧Space` by default) to search the nearest dock entirely from the keyboard.
- Export or import a complete configuration or one portable profile.

### Native macOS behavior

- See running indicators and optional recent/running applications.
- Preview and switch between an app’s windows across displays and Desktops.
- Use native context menus for application, document, folder, and Trash actions.
- Honor Reduce Motion, Increased Contrast, VoiceOver, and keyboard navigation.
- Optionally launch FreeDock when you sign in.

### Built for reliability

- Save configuration atomically to `~/.config/freedock.json`.
- Keep three rotating recovery generations and automatically recover from damaged configuration files.
- Undo destructive dock, profile, theme, history, and item actions during the current session.
- Run focused interaction regression tests for hide/reveal, resizing, reordering, Trash, and multi-display recovery.

## Build from source

Requirements:

- macOS 12 or later
- Xcode 16 or later with Swift 6
- Apple Silicon or Intel Mac

```bash
git clone https://github.com/Rubyherp/FreeDock.git
cd FreeDock
make run
```

`make run` builds a proper menu-bar `.app` bundle at `build/FreeDock.app` and opens it. Avoid `swift run` for normal use: it launches the executable without the bundle metadata FreeDock needs for menu-bar agent behavior.

Other useful commands:

```bash
make test              # Run the complete test suite
make test-reliability  # Run high-risk interaction scenarios
make bundle            # Build without opening the app
make release           # Build an optimized, ad-hoc-signed app
```

## macOS security notice

FreeDock’s local builds are ad-hoc signed because the project does not currently use a paid Apple Developer account. Accessibility or Screen Recording permission may need to be granted again after each rebuild, because the grant is keyed to the binary’s signature.

There is no prebuilt download: build from source as above. That matters more since macOS 26, which blocks unsigned or ad-hoc-signed apps that arrive with a quarantine flag — clearing the attribute or right-clicking to open no longer gets past Gatekeeper, so a downloaded ad-hoc build simply will not launch. A locally built copy has no quarantine flag and runs normally.

This does not affect the source code or MIT license. A signed and notarized release needs a Developer ID; the release workflow already supports it and skips those steps when the credentials are absent.

## Getting started

1. Run FreeDock and open its grid icon in the menu bar.
2. Choose **New Dock → Horizontal** or **Vertical**.
3. Drag applications, files, or folders from Finder into the dock.
4. Right-click dock items for additional actions and customization.
5. Open **Preferences** to configure profiles, displays, appearance, shortcuts, automation, backups, and permissions.
6. Use **Lock Dock Positions** after arranging your workspace. The lock prevents moving and resizing, and stays enabled across restarts.

The welcome guide appears on a fresh install and can be reopened from the FreeDock menu.

## Permissions and privacy

FreeDock works as a launcher without optional macOS permissions.

| Permission | Used for | Required? |
| --- | --- | --- |
| Accessibility | Discovering and focusing application windows | Only for window switching |
| Screen Recording | Creating live window thumbnails | No; title and app-icon cards remain available |

Window discovery and focus happen locally. Thumbnails are held only in a small memory cache and are never written to disk. Recent Files records only documents successfully opened through FreeDock, stores at most 50 local paths, and can be cleared at any time.

FreeDock does not include analytics, advertising, online accounts, or feature paywalls.

## Configuration and recovery

Profiles, docks, appearance themes, shortcuts, and automation rules are stored in:

```text
~/.config/freedock.json
```

Recent files and applications live in the separate lightweight `~/.config/freedock.history.json` file. App switching does not rotate configuration backups, and app history tracking is paused when no active dock shows recent/running apps.

Custom item artwork is deduplicated by SHA-256 in `~/.config/freedock.icons/`. Configuration and profile exports embed the artwork so they remain portable. Keep this directory alongside local recovery files; icon blobs are retained because older backups may still reference them. Format 11 reads older configurations but omits duplicate legacy output keys.

Pinned files and folders use bookmarks to follow Finder renames and moves. Drop Finder files onto a folder or Downloads stack to move them into it, or hold Option to copy. Existing destination files are never overwritten. Hover over a stack during a drag for 0.6 seconds to open it.

Settings → Behavior includes reveal delay, hiding in fullscreen apps, and searching all active-profile docks with Quick Launch. Settings → Content provides editable labels, item removal and drag reordering, plus import of macOS Dock folders. Window previews offer Close and Minimize on hover, and middle-click closes a window when an exact Accessibility target is available.

Before replacing a changed, valid configuration, FreeDock rotates these recovery files:

```text
freedock.json.bak
freedock.json.bak.1
freedock.json.bak.2
```

If the primary file is damaged, FreeDock loads the newest valid recovery generation and repairs the primary file. A previous version can also be restored from **Preferences → Backup & Restore**.

## Project status

FreeDock is actively developed. The core dock, profile, organization, window-switching, appearance, backup, and accessibility features are implemented and covered by automated tests. See the [roadmap](docs/ROADMAP.md) for planned work and areas where contributors can help.

## Contributing

Contributions, bug reports, design feedback, documentation improvements, and focused feature proposals are welcome. Start with [CONTRIBUTING.md](CONTRIBUTING.md), follow the [Code of Conduct](CODE_OF_CONDUCT.md), and use the issue templates when reporting a problem or suggesting a feature.

Please report security vulnerabilities privately using [SECURITY.md](SECURITY.md).

## License

FreeDock is available under the [MIT License](LICENSE).
