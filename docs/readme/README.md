# FreeDock artwork and screenshots

The [project license](../../LICENSE) covers the FreeDock artwork and capture scripts
to the extent the project holds rights in them. Third-party names and system interface
elements remain subject to their respective owners’ terms.

## App resources

- The [icon master](../logo.png) was generated for FreeDock with OpenAI image generation from a text description of a tray and three raised keys. No reference image was supplied. The [app icon](../../Resources/AppIcon.icns) packages this artwork at macOS icon sizes.
- The [support QR code](../qr-code.png) was generated with Core Image from the [support page URL](https://www.buymeacoffee.com/thksalot) and decoded to verify its destination. It contains no service logo.

## README and social preview

The [capture program](../../scripts/showcase/main.swift) renders FreeDock’s production SwiftUI views in offscreen windows. It draws the demo icons, landscape wallpaper and sample illustrations in code. The windows and thumbnails use sample data. The program does not start the normal app delegate or capture the desktop.

| Image | Source |
| --- | --- |
| [Two docks](multiple-docks.webp) | Two instances of `DockContentView` with custom artwork |
| [Settings](appearance.webp) | `DockPreferencesView` with the Workday profile |
| [Window switcher](window-switcher.webp) | `WindowPreviewView` with three sample thumbnails |
| [Social preview](../social-preview.png) | FreeDock icon and name over the sample landscape |

To refresh these four images, run the following from the repository root on a Mac
with a Swift 6 toolchain and `cwebp`. The script compiles a temporary copy of the
app and replaces the images in this directory and the social preview PNG.

```bash
./scripts/showcase/capture.sh
```

Inspect the results at README width and update the alt text when the scene changes.
