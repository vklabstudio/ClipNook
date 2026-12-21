# ClipNook

ClipNook is a local clipboard manager for macOS 13 or later. Find a past copy from the menu bar, retrieve the latest text from the right edge, or drag a saved image back into your work.

- **Quick Copy** previews the newest text from a small tab on the right edge.
- **Image Shelf** captures and reuses PNG and JPEG images up to 1 MB each.
- **Search and filters** help you find text, links, prompts, pinned clips, and possible credentials.
- **Local storage** keeps text history and the image shelf on your Mac.

## Getting started

**[Download ClipNook 1.1 for macOS (DMG)](https://github.com/vklabstudio/ClipNook/releases/download/v1.1/ClipNook-v1.1-macOS-universal.dmg)** (Apple Silicon and Intel, macOS 13+).

1. Open the downloaded DMG.
2. Drag ClipNook onto the Applications folder shortcut.
3. Eject the disk image and open ClipNook from Applications or Spotlight.

[ZIP download](https://github.com/vklabstudio/ClipNook/releases/download/v1.1/ClipNook-v1.1-macOS-universal.zip) is also available.

The app is ad-hoc signed and has not been notarized by Apple. macOS may block first launch. See [Apple's guidance on opening downloaded apps](https://support.apple.com/en-us/102445). If you prefer to compile from the source, see [Build locally](#build-locally).

Reopen ClipNook at any time by searching for ClipNook in Spotlight. Click the clipboard icon in the menu bar for full history. Hover a history row to reveal its copy icon and click the row to restore the original text.

Hover the faint clipboard tab on the right edge to preview only the newest recorded clip. Hover the preview to reveal Copy. Click the preview to copy and close it, then paste with ⌘V. The tab shows “No recent clip” until a new clip is recorded or you copy from the menu-bar history. Full history keeps the copied item. Moving away or clicking anywhere outside the preview dismisses it. For a sensitive clip, the preview shows a masked status and copying stays in the menu-bar history.

Use search or the All, Text, Links, Prompts, Sensitive, and Pinned filters to find a clip. The settings menu controls recording and right-edge activation. Pausing skips new copies and preserves saved items. Clear History removes all saved clips, including pins.

ClipNook saves up to 100 unique plain-text clips on this Mac, including links. Pins are protected from automatic eviction. Each clip can contain up to 64 KiB of UTF-8 text. Images are stored separately in Image Shelf. Other file types and rich text formatting are outside this version. ClipNook skips common sensitive and temporary clipboard markers. Sensitive text without those markers can still be recorded, so pause recording before copying it. macOS may ask for clipboard access.

## Image Shelf

Click **Images** in the menu-bar popover to see image thumbnails. Copy a PNG or JPEG while recording is enabled, or drag a PNG/JPEG file onto the shelf or right-edge tab. ClipNook also normalizes TIFF image data from the macOS clipboard to PNG when it fits the limit.

A brief green outline on the right-edge tab confirms a recorded or restored copy. Click a thumbnail to copy its image. Drag it into an app that accepts images by drag and drop. Right-click a thumbnail to remove it. The shelf keeps the latest 16 distinct images locally, up to 1 MB each. Image files dropped directly onto the shelf leave the clipboard contents alone.

### Image Shelf in use

| Image Shelf | Right-edge copy confirmation |
| --- | --- |
| ![ClipNook Image Shelf with a copied PNG](docs/media/image-shelf.png) | ![ClipNook edge tab pulsing green after a copy](docs/media/copy-glow.gif) |

## Automatic categories

ClipNook classifies clips on the Mac with local rules. It recognizes links, prompt-like instructions, common API token formats and credential labels. Unlabelled 6-, 8- and 12-digit strings are marked Possible passcode. Single tokens of at least eight characters with uppercase, lowercase, digits and punctuation or symbols are marked Possible password.

Sensitive rows are masked, omitted from text search, and kept in memory until cleared, evicted or the app quits. Copying them asks for confirmation. On upgrade, existing clips are reclassified and sensitive matches are removed from the current saved history. These rules can flag ordinary IDs and miss passwords or tokens that use other formats.

## Menu-bar commands

Right-click or Control-click the menu-bar icon for Settings, Check for Updates, About ClipNook, and Quit ClipNook. The local build reports that updates are unavailable until a release feed is configured. For distribution, set the Info.plist string `ClipNookReleaseFeedURL` to the public GitHub repository’s latest-release API URL.

## Build locally

Install the Xcode Command Line Tools, then run these commands from the source folder.

```sh
./build.sh
open build/ClipNook.app
```

The script builds an ad-hoc-signed app for the current Mac’s architecture. It uses Apple frameworks and has no third-party dependencies.
