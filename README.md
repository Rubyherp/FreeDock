<p align="center">
  <img src="docs/logo.png" width="88" alt="FreeDock app icon">
</p>

<h1 align="center">FreeDock</h1>

<p align="center">
  <strong>A dock for every part of your day.</strong><br>
  Create independent macOS docks for your apps, files and folders.<br>
  Switch your whole setup between work, projects and downtime.
</p>

<p align="center">
  <a href="#install"><strong>Install FreeDock →</strong></a>
  &nbsp;·&nbsp;
  <a href="#features">Explore features</a>
  &nbsp;·&nbsp;
  <a href="docs/USAGE.md">User guide</a>
</p>

<p align="center">
  <a href="https://github.com/Rubyherp/FreeDock/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/Rubyherp/FreeDock/ci.yml?branch=main&amp;label=CI" alt="CI status"></a>
  <a href="#requirements"><img src="https://img.shields.io/badge/macOS-12%2B-blue" alt="macOS 12 or later; see requirements"></a>
  <a href="#requirements"><img src="https://img.shields.io/badge/Apple%20Silicon%20%7C%20Intel-grey" alt="Apple Silicon and Intel"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT license"></a>
</p>

<p align="center">
  <img src="docs/readme/multiple-docks.webp" width="880" alt="A vertical light dock for creative tools and a horizontal dark dock for everyday apps over a sunset landscape">
  <br><sub>Two independent docks on one desktop. Staged with sample apps and custom icons.</sub>
</p>

## Features

Keep everyday apps in one dock and project tools in another. FreeDock runs alongside the macOS Dock, with independent layouts for the way you use your Mac.

| Make it yours | What you can do |
| --- | --- |
| **Give each workspace its own dock** | Add horizontal or vertical docks on any display, each with its own apps, size, magnification and auto-hide behavior. |
| **Change gears with profiles** | Switch layouts from the menu bar or a shortcut. Automate switches when an app becomes active or a display connects. |
| **Keep files within reach** | Pin documents and folders, browse folder stacks, and add Downloads or Recent Files. Drag items between docks; hold Option to copy. |
| **Find the right window** | Preview an app’s windows across displays and Spaces, then focus the one you need. Live thumbnails use optional Screen Recording access. |
| **Launch from the keyboard** | Press <kbd>⌘</kbd> <kbd>⇧</kbd> <kbd>Space</kbd> to search the nearest dock with Quick Launch. Shortcuts are configurable. |
| **Match your desktop** | Choose glass, light or dark; adjust opacity, blur, corners and shadows; reuse a theme across docks. |

<p align="center">
  <img src="docs/readme/appearance.webp" width="800" alt="FreeDock Settings showing the Workday profile with Everyday and Studio docks, a live preview and three appearance choices">
  <br><sub>Preview your changes as you adjust each dock.</sub>
</p>

<details>
<summary><strong>See window previews in action</strong></summary>

<p align="center">
  <img src="docs/readme/window-switcher.webp" width="880" alt="FreeDock window switcher beside the Studio dock with three sample illustrations and their titles">
</p>

Window switching requires Accessibility access. Without Screen Recording access, FreeDock shows window titles and app icons instead of live thumbnails.

</details>

Native context menus, running indicators, session undo, configuration backups and import/export round out the workflow. FreeDock supports VoiceOver, keyboard navigation, Reduce Motion and Increased Contrast. [See the full feature guide →](docs/USAGE.md#features-in-detail)

## Install

**FreeDock currently installs from source.** There is no prebuilt release to download. You will need Terminal and a Swift 6 toolchain; no Apple Developer membership is needed to build locally.

### Requirements

| | Requirement |
| --- | --- |
| macOS | **12 or later** is the app’s deployment target. CI runs on **macOS 15**; older versions are not tested by current CI. Launch at login requires macOS 13+. |
| Mac | Apple Silicon or Intel. The quick install builds for your Mac’s architecture. |
| Build tools | Git, `make` and **Swift 6 or later**. Use Xcode or Command Line Tools that include Swift 6, on a compatible macOS version. |

1. **Check your build tools.** In Terminal, run:

   ```bash
   swift --version
   git --version
   make --version
   ```

   Swift should report version 6 or later. If tools are missing, install Apple’s Command Line Tools with `xcode-select --install`, then check again. [Swift’s macOS setup guide](https://www.swift.org/install/macos/) has more options.

2. **Build and launch FreeDock.**

   ```bash
   git clone https://github.com/Rubyherp/FreeDock.git
   cd FreeDock
   make run
   ```

   This creates `build/FreeDock.app` and opens it. Future launches can open that bundle directly. `make run` quits any running FreeDock before launching the new build.

3. **Keep it in Applications (optional).** Quit FreeDock, copy `build/FreeDock.app` into your Applications folder in Finder, then open that copy.

Use `make bundle` to build without launching. [Build commands and signing details →](docs/USAGE.md#build-and-development-commands)

## Make your first dock

1. Click FreeDock’s grid icon in the menu bar and choose **New Dock → Horizontal** or **Vertical**.
2. Drag apps, files or folders from Finder into the dock. Right-click an item for more actions.
3. Open **Settings…** to adjust appearance and behavior, or create a profile for another activity.
4. Choose **Lock Dock Positions** from the menu bar when your layout feels right.

> On first launch FreeDock creates a starter dock with a few common apps already in it; edit it, add another with **New Dock**, or delete it — nothing is locked.

The welcome guide opens on first launch. Reopen it any time with **Welcome to FreeDock…** in the menu bar.

## Permissions and privacy

The launcher works without optional macOS permissions. Enable these in **Settings → Privacy** when you want window features:

| Permission | What it enables |
| --- | --- |
| Accessibility | Discovering and focusing application windows |
| Screen Recording | Live window thumbnails; title and app-icon cards work without it |

Window discovery and thumbnails stay on your Mac; thumbnails are cached in memory and never saved to disk. Recent Files tracks documents opened through FreeDock, keeps the 50 most recent, and can be cleared. The app has no networking code, analytics, telemetry, ads, accounts or paywalls.

Configuration and profile exports exclude recent activity. Pinned paths and bookmarks can still reveal personal details. [Review your export before sharing it](docs/USAGE.md#sharing-an-export).

Local builds are ad-hoc signed, so rebuilding may require granting window permissions again. [Configuration, recovery and signing →](docs/USAGE.md)

## Help and contribute

FreeDock is actively developed in SwiftUI and AppKit, with no third-party dependencies. Bug reports, design feedback, documentation and focused feature proposals are welcome.

- [Report a bug or request a feature](https://github.com/Rubyherp/FreeDock/issues/new/choose)
- [Read the user guide](docs/USAGE.md) · [Roadmap](docs/ROADMAP.md) · [Performance notes](docs/PERFORMANCE.md)
- [Contributing](CONTRIBUTING.md) · [Code of Conduct](CODE_OF_CONDUCT.md) · [Report a security issue privately](SECURITY.md)

Before opening a code PR, run `make ci` (Swift formatting, whitespace checks and tests). See [Contributing](CONTRIBUTING.md) for the full CI requirements.

## Support FreeDock

Every feature is free. If FreeDock earns a place on your desktop, you can support development and the maintainer’s studies:

<p align="center">
  <a href="https://www.buymeacoffee.com/thksalot"><strong>Buy me a coffee</strong></a><br><br>
  <a href="https://www.buymeacoffee.com/thksalot"><img src="docs/qr-code.png" width="100" alt="Scan to support FreeDock on Buy Me a Coffee"></a>
</p>

## License

[MIT](LICENSE) — Copyright (c) 2026 Rubyherp. [Artwork and screenshot sources](docs/readme/README.md).
