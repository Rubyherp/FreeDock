<p align="center">
  <img src="docs/logo.png" width="80" alt="">
</p>

<h1 align="center">FreeDock</h1>

<p align="center">
  <strong>Put more than one dock on your Mac.</strong><br>
  Keep everyday apps along the bottom, project tools on the side and a different layout on each display.
</p>

<p align="center">
  <a href="#install"><strong>Install</strong></a> ·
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

FreeDock runs on Apple Silicon and Intel Macs with macOS 12 or later. The prebuilt app needs no Xcode.

### Homebrew Cask

Already using the source formula? [Switch to the cask](#switch-from-the-source-formula) first.

```bash
brew tap Rubyherp/freedock https://github.com/Rubyherp/FreeDock.git
brew install --cask rubyherp/freedock/freedock
open /Applications/FreeDock.app
```

Homebrew installs the app directly in Applications. If Homebrew asks you to trust the cask, check that the source is `https://github.com/Rubyherp/FreeDock.git` before accepting.

### Direct download

Download the **DMG** from the [latest release](https://github.com/Rubyherp/FreeDock/releases/latest), open it and drag FreeDock into Applications.

**First launch:** The prebuilt app is ad-hoc signed and has not been notarized by Apple. If macOS blocks it, verify the source before proceeding. If you trust the download, follow [Apple’s instructions for opening an unnotarized app](https://support.apple.com/en-us/102445). On recent macOS versions, try opening FreeDock once, then look for **System Settings → Privacy & Security → Open Anyway**.

## Update with Homebrew

Quit FreeDock from its menu bar icon, then run:

```bash
brew update
brew upgrade --cask rubyherp/freedock/freedock
open /Applications/FreeDock.app
```

The cask updates the Applications copy in place. If window switching or thumbnails stop working, check Accessibility and Screen Recording in **System Settings → Privacy & Security**. macOS may ask you to grant access again after an update.

### Switch from the source formula

Quit FreeDock. If you manually copied FreeDock into Applications, move that copy out of Applications first so Homebrew can install the cask. Keep your settings in `~/.config`.

```bash
brew update
brew uninstall --formula rubyherp/freedock/freedock
brew install --cask rubyherp/freedock/freedock
open /Applications/FreeDock.app
```

Use Applications or Spotlight to launch the cask. The `freedock` Terminal launcher belongs to the source formula.

### Build from source

<details>
<summary>Install the latest main branch with Homebrew or make</summary>

Install **Xcode with Swift 6 or later** and open it once to finish setup. The standalone Command Line Tools can lack the SwiftUI macros FreeDock uses. No Apple Developer membership is required.

**Homebrew formula**

```bash
brew tap Rubyherp/freedock https://github.com/Rubyherp/FreeDock.git
brew install --formula --HEAD rubyherp/freedock/freedock
freedock
```

To update, quit FreeDock and run `brew upgrade --formula --fetch-HEAD rubyherp/freedock/freedock`. Run `freedock` to reopen it. If you copied the app to Applications manually, run `open -R "$(brew --prefix freedock)/FreeDock.app"`, copy the selected app in Finder, paste into Applications and choose **Replace**.

**Clone and run**

```bash
git clone https://github.com/Rubyherp/FreeDock.git
cd FreeDock
make run
```

`make run` builds `build/FreeDock.app`, quits any running copy and opens the new one. Use `make bundle` to build without launching or `make release` for a universal build. [Build commands and signing details](docs/USAGE.md#build-and-development-commands)

Check your Swift version with `swift --version`. If the build reports that `SwiftUIMacros` is missing, run `xcode-select -p`. If it points to `/Library/Developer/CommandLineTools`, select your Xcode installation in **Xcode → Settings → Locations → Command Line Tools**, then retry the build.

</details>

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
