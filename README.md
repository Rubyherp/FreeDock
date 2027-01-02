<p align="center">
  <img src="docs/logo.png" width="80" alt="">
</p>

<h1 align="center">FreeDock</h1>

<p align="center">
  <strong>Put more than one dock on your Mac.</strong><br>
  Keep everyday apps along the bottom, project tools on the side and a different layout on each display.
</p>

<p align="center">
  <a href="#install"><strong>Build and install</strong></a> ·
  <a href="#window-switching">Window switching</a> ·
  <a href="#quick-launch">Keyboard shortcuts</a> ·
  <a href="docs/USAGE.md">User guide</a> ·
  <a href="CONTRIBUTING.md">Contribute</a>
</p>

![FreeDock running on macOS with a light vertical dock for Photos, Freeform, Preview and Music and a dark horizontal dock for everyday apps and a folder stack](docs/readme/multiple-docks.webp)

<p align="center">
  <a href="https://github.com/Rubyherp/FreeDock/actions/workflows/ci.yml"><img src="https://github.com/Rubyherp/FreeDock/actions/workflows/ci.yml/badge.svg?branch=main" alt="Build and test status"></a>
  <img src="https://img.shields.io/badge/macOS-12%2B-333333" alt="macOS 12 or later">
  <img src="https://img.shields.io/badge/Apple%20Silicon%20%26%20Intel-555555" alt="Apple Silicon and Intel">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-22863a" alt="MIT license"></a>
</p>

FreeDock runs alongside the macOS Dock. Each dock has its own apps, files, folders, appearance and auto-hide settings. A **profile** saves a whole layout. Switch profiles with a shortcut, or have FreeDock switch automatically when you connect a display or bring an app to the front.

## Install

Both Homebrew and `make` build FreeDock from source. Install **Xcode with Swift 6 or later** and open it once to finish setup. The standalone Command Line Tools can lack the SwiftUI macros FreeDock uses. No Apple Developer membership is required.

**With Homebrew** (builds from source via this repository’s tap):

```bash
brew tap Rubyherp/freedock https://github.com/Rubyherp/FreeDock.git
brew install --HEAD Rubyherp/freedock/freedock
freedock
```

**Or clone and run with `make`:**

```bash
git clone https://github.com/Rubyherp/FreeDock.git
cd FreeDock
make run
```

`make run` builds `build/FreeDock.app`, quits any running copy and opens the new one. To keep FreeDock in Applications, quit it and drag `FreeDock.app` there in Finder (with Homebrew, copy `$(brew --prefix freedock)/FreeDock.app` into `/Applications`).

<details>
<summary>Build tools and macOS compatibility</summary>

Check your Swift version with `swift --version`. If the build reports that `SwiftUIMacros` is missing, run `xcode-select -p`. If it points to `/Library/Developer/CommandLineTools`, select your Xcode installation in **Xcode → Settings → Locations → Command Line Tools**, then retry the build.

The app targets macOS 12 and later on Apple Silicon and Intel. Your build machine must support Swift 6. CI runs on macOS 15, and launch at login requires macOS 13 or later.

Use `make bundle` to build without launching or `make release` for a universal build. [Build commands and signing details](docs/USAGE.md#build-and-development-commands)

</details>

## Update with Homebrew

New Homebrew installs build the latest commit on `main`. To update an existing install, quit FreeDock from its menu bar icon, then run:

```bash
brew upgrade --fetch-HEAD freedock
```

If you normally launch FreeDock from Terminal, run `freedock` to reopen it.

**If you copied FreeDock to Applications**, Homebrew leaves that copy unchanged. After each upgrade, reveal the updated app in Finder:

```bash
open -R "$(brew --prefix freedock)/FreeDock.app"
```

Copy the selected `FreeDock.app` with <kbd>⌘C</kbd>, open Applications with <kbd>⇧⌘A</kbd>, then paste with <kbd>⌘V</kbd>. Choose **Replace** and reopen FreeDock from Applications.

If window switching or thumbnails stop working after an update, check **System Settings → Privacy & Security**. macOS may ask you to grant Accessibility or Screen Recording access again.

## Set up your docks

1. **Fill the starter dock.** Drag apps, files or folders from Finder. To bring over your existing pins, open **Settings → Content → Import from macOS Dock**.
2. **Add a second dock.** Click FreeDock’s grid icon in the menu bar and choose **New Dock → Vertical** or **Horizontal**. Drag an item between docks to move it, or hold <kbd>⌥</kbd> to copy it.
3. **Keep docks in place.** Choose **Lock Dock Positions** to prevent accidental moves. Use **New Profile…** in the profile menu to set up another workspace.

| Browse a folder | Style each dock |
| --- | --- |
| [![A vertical dock with the Field Notes folder open as a grid of subfolders](docs/readme/folder-stack.webp)](docs/readme/folder-stack.webp) | [![FreeDock Settings showing the Everyday and Studio docks, a live preview, appearance choices and opacity](docs/readme/appearance.webp)](docs/readme/appearance.webp) |
| Click a pinned folder to browse it in a grid or list. Press <kbd>Return</kbd> to open a subfolder and <kbd>⌘</kbd> <kbd>←</kbd> to go back. | Choose Glass, Light or Dark, then adjust opacity, blur, corners and shadows. Save a theme to reuse it on another dock. |

## Window switching

Have several Firefox windows open? Hover over Firefox in FreeDock, then click the window you want. The same gesture works with other apps that have multiple windows.

![FreeDock showing three of four Firefox windows, with Color Study marked Current, Trail Guide selected and Trip Planner beside it](docs/readme/window-switcher.webp)

For keyboard control, right-click the app and choose **Show Windows…**. Use <kbd>Tab</kbd> or the arrow keys to move between windows, <kbd>Return</kbd> to switch and <kbd>Esc</kbd> to dismiss. In the screenshot, pressing <kbd>Return</kbd> switches from **Color Study** to **Trail Guide**.

Each browser window gets one card showing its active tab. To see two tabs side by side in the switcher, move one into a separate window.

Enable **Accessibility** in [Settings → Privacy](#permissions-and-privacy) to switch windows. Add **Screen Recording** for live thumbnails.

## Quick Launch

Press <kbd>⌘</kbd> <kbd>⇧</kbd> <kbd>Space</kbd> and start typing. The dock nearest your pointer highlights matches. In this example, `ma` finds **Mail** and **Maps**.

![Quick Launch with ma typed in the search field, Mail selected and Maps highlighted as the second match](docs/readme/quick-launch.webp)

| Default shortcut | Action |
| --- | --- |
| <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>Space</kbd> | Show or hide your docks |
| <kbd>⌘</kbd> <kbd>⇧</kbd> <kbd>Space</kbd> | Toggle Quick Launch |
| Arrow keys or <kbd>Tab</kbd> | Move between matches |
| <kbd>Return</kbd> / <kbd>Esc</kbd> | Open the selection or dismiss the search |

You can change the global shortcuts and assign a shortcut to each profile in Settings. [Explore profiles, smart stacks and more](docs/USAGE.md#features-in-detail)

## Permissions and privacy

Launching apps and browsing folders work without extra permissions. For window switching, open **Settings → Privacy**.

- **Accessibility** lets FreeDock find and focus individual windows.
- **Screen Recording** adds live thumbnails to window previews. Without it, you still see app icons and window titles.

Thumbnails stay in memory. FreeDock keeps your configuration and recent activity on your Mac and has no analytics or accounts. Exports omit recent activity, but pinned paths, bookmarks and automation rules can identify you. [Check an export before sharing](docs/USAGE.md#sharing-an-export).

## Contribute

FreeDock uses SwiftUI and AppKit with no third-party dependencies. Run `make ci` before submitting code.

[Report a bug or request a feature](https://github.com/Rubyherp/FreeDock/issues/new/choose) · [Contributing guide](CONTRIBUTING.md) · [Roadmap](docs/ROADMAP.md) · [Performance](docs/PERFORMANCE.md) · [Code of conduct](CODE_OF_CONDUCT.md) · [Report a vulnerability privately](SECURITY.md)

<details>
<summary>Support FreeDock</summary>

Every feature is free. If FreeDock helps you, [buy me a coffee](https://www.buymeacoffee.com/thksalot) to support development and my studies.

<a href="https://www.buymeacoffee.com/thksalot"><img src="docs/qr-code.png" width="100" alt="Scan to support FreeDock on Buy Me a Coffee"></a>

</details>

[MIT license](LICENSE) · © 2026 Rubyherp · [Artwork and screenshot credits](docs/readme/README.md)
