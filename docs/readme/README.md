# README presentation notes

Reviewed on 14 December 2026. These notes document the presentation choices and screenshot refresh work for maintainers.

## Patterns applied

- [GitHub’s README guidance](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-readmes): explain what the project does, why it helps, how to start, and where to find help and contributors. Keep deeper documentation in linked files, using relative repository links.
- [Rectangle](https://github.com/rxhanson/Rectangle#readme): lead with a concrete macOS utility description and an app screenshot; place requirements and installation near the top, before advanced usage.
- [Maccy](https://github.com/p0deje/Maccy#readme): keep feature benefits short, state the platform requirement, and follow installation with numbered usage steps.
- [Ice](https://github.com/jordanbaird/Ice#readme): use a recognizable app identity, a prominent installation link, restrained badges and captioned feature images.

FreeDock applies these patterns with an installation link above the hero image, a short feature table, numbered setup instructions, and a separate [user guide](../USAGE.md). Installation accurately points to a local build: the repository’s GitHub Releases API returned no published releases during this review. No Homebrew or downloadable installer route is advertised.

## Image provenance and optimization

All images below come from existing repository screenshots. No UI elements were generated or added. Original PNGs remain available in `docs/`.

| README asset | Source | Encoding |
| --- | --- | --- |
| `appearance.webp` | [`showcase-preferences.png`](../showcase-preferences.png) | Lossless WebP, preserving small settings text |
| `multiple-docks.webp` | [`showcase-multiple-docks.png`](../showcase-multiple-docks.png) | WebP quality 88 |
| `window-switcher.webp` | [`showcase-window-switcher.png`](../showcase-window-switcher.png) | WebP quality 88 |

The three README images total about 125 KiB, versus about 1,079 KiB for the source PNGs (approximately 88% smaller). Dimensions are unchanged. Descriptive alt text remains in the README, and the window-preview image is in a disclosure section to keep the main page short.

Reproduce from the repository root with the WebP command-line tools (`cwebp` is an image-maintenance tool, not an app dependency):

```bash
cwebp -quiet -lossless -m 6 docs/showcase-preferences.png -o docs/readme/appearance.webp
cwebp -quiet -q 88 -m 6 -sharp_yuv docs/showcase-multiple-docks.png -o docs/readme/multiple-docks.webp
cwebp -quiet -q 88 -m 6 -sharp_yuv docs/showcase-window-switcher.png -o docs/readme/window-switcher.webp
```

## Screenshot refresh still needed

FreeDock opened through the native app tool, but that tool reported “Screenshot unavailable.” These are reused screenshots, not fresh captures of the current build. The clean Settings screenshot is the hero; the existing desktop images show the dock and preview interactions but also include unrelated desktop UI.

When capture is available, replace the desktop images with a staged current build: a Workday profile, horizontal everyday-app dock, vertical project dock, and public or sample windows for previews. Hide unrelated menu-bar items and desktop utilities. Exclude account names, notifications, private documents, browser history and personal paths. Check the resulting images for readable labels at the README’s displayed width, and update the encodings and alt text together.

## Verification

`make bundle` completed successfully, and the generated bundle passed `plutil -lint` and `codesign --verify --deep --strict`. The `make run` recipe was checked against the Makefile without relaunching the app. Requirements, shortcuts, profile automation, permissions, local storage, build targets and licensing were checked against the owning project files.

All 34 local file, image and heading references in the updated documentation resolve. The CI page, issue chooser and four badge URLs returned HTTP 200; the Swift setup guide and comparable-app READMEs were also retrieved. The existing Buy Me a Coffee destination returned HTTP 403 to the automated checker, so its availability could not be confirmed; its URL and QR code were preserved. Documentation and image changes do not alter app behavior; the app test suite was not rerun.
