# FreeDock artwork and screenshots

The [project license](../../LICENSE) covers the FreeDock artwork and capture scripts
to the extent the project holds rights in them. Third-party names and system interface
elements remain subject to their respective owners’ terms.

## App resources

- The [icon master](../logo.png) was generated for FreeDock with OpenAI image generation from a text description of a tray and three raised keys. No reference image was supplied. The [app icon](../../Resources/AppIcon.icns) packages this artwork at macOS icon sizes.
- The [support QR code](../qr-code.png) was generated with Core Image from the [support page URL](https://www.buymeacoffee.com/thksalot) and decoded to verify its destination. It contains no service logo.

## README screenshots

The [capture program](../../scripts/showcase/main.swift) runs a temporary build of FreeDock with a separate home directory. It opens the app’s actual panels using installed macOS applications and a sample folder named Field Notes. ScreenCaptureKit captures only the selected windows of that process. The program leaves the desktop wallpaper and your saved docks alone.

| Screenshot | What is on screen |
| --- | --- |
| [Two docks](multiple-docks.webp) | The Everyday and Studio docks in the Workday profile |
| [Window switching](window-switcher.webp) | Firefox with Color Study active and Trail Guide selected in FreeDock |
| [Quick Launch](quick-launch.webp) | A search for `ma` on the Everyday dock in Light mode |
| [Folder stack](folder-stack.webp) | Field Notes opened from a vertical dock in grid view |
| [Settings](appearance.webp) | The Appearance pane with a live preview of Everyday |

The backdrop is [Grand Teton National Park Mountains](https://commons.wikimedia.org/wiki/File:Grand_Teton_National_Park_Mountains.jpg) by The People's Internet, released under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). The image fills a temporary background window. The macOS application icons appear as part of the running interface.

The [social preview](../social-preview.png) uses the FreeDock logo over an original landscape drawn in SwiftUI. It is a separate illustration.

### Firefox window switcher

The Firefox screenshot was captured separately. A temporary build restricted window discovery to a disposable Firefox process with four local demo pages. The **Show Windows…** panel counts all four browser windows and shows three live previews at a time. Scroll to see the fourth. The untitled background window that macOS also reports for Firefox is excluded.

To refresh this image, use a test session with only sample browser windows open. Enable Accessibility and Screen Recording for FreeDock, right-click Firefox in the dock, choose **Show Windows…** and press Tab to highlight another window. Capture the panel and dock together. Check every visible title and thumbnail before sharing. The script below leaves this image untouched.

### Refresh the other images

Use a Mac with macOS 14.4 or newer, Swift 6, `cwebp` and an active desktop session. Run these commands from the repository root. The first downloads the backdrop to a temporary file. You can also supply your own local wallpaper to the script.

```bash
wallpaper=$(mktemp)
curl --fail --location 'https://upload.wikimedia.org/wikipedia/commons/9/92/Grand_Teton_National_Park_Mountains.jpg' --output "$wallpaper"
./scripts/showcase/capture.sh "$wallpaper"
```

The demo briefly takes keyboard focus. Leave the mouse and keyboard idle until the windows close. Review the four WebP files and the social card before committing. Check for clipped panels, unexpected text or personal information, and update the README alt text if the scenes change.
