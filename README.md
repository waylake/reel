<div align="center">

<img src="icon-source/reel-icon-1024.png" width="128" alt="Reel app icon">

# Reel

**Paste a video to download it. Paste a collection to choose what to keep.**

A tiny, native macOS menu bar downloader for YouTube and 1,800+ other sites,<br>
powered by [yt-dlp](https://github.com/yt-dlp/yt-dlp) and [ffmpeg](https://ffmpeg.org).

[![Latest release](https://img.shields.io/github/v/release/waylake/reel?label=release&color=14b8a6)](https://github.com/waylake/reel/releases/latest)
[![Tests](https://img.shields.io/github/actions/workflow/status/waylake/reel/test.yml?branch=main&label=tests)](https://github.com/waylake/reel/actions/workflows/test.yml)
![macOS 14+](https://img.shields.io/badge/macOS-14%2B-black?logo=apple)
![Swift](https://img.shields.io/badge/Swift-5-F05138?logo=swift&logoColor=white)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE.md)

[**Download**](https://github.com/waylake/reel/releases/latest) · [Website](https://waylake.github.io/reel/) · [Features](#features) · [Install](#install) · [Build from source](#build-from-source) · [Contributing](CONTRIBUTING.md)

<br>

<img src="docs/screenshots/main-window.png" width="860" alt="Reel main window showing downloads as thumbnail cards">

</div>

## Why Reel?

Most downloaders make you paste a URL into a text field, pick a format, then press a button. Reel skips all of that:

1. Copy a video link in your browser (<kbd>⌘</kbd> <kbd>C</kbd>).
2. Switch to Reel and press <kbd>⌘</kbd> <kbd>V</kbd>, or drag the link onto the window.
3. Single videos start immediately using your default format and folder. For a video with a playlist, choose the current video or browse the list. Channels and playlists wait for confirmation.

Use ⇧⌘V to review a single video and choose a different format or destination just this once.

## Features

|  |  |
| --- | --- |
| 📋 **Clipboard-first** | Reel notices media links you copy. Press <kbd>⌘</kbd> <kbd>V</kbd> in Reel to add one, or drag links (or a `.txt` list) onto the window. |
| 🖼️ **Library** | Switch between rows and thumbnail cards. Search by title or URL with ⌘F, filter by status and retry failures. |
| 🎚️ **Presets** | Best quality MP4, 1080p (H.264 for compatibility), MP3, M4A, or the original file as-is. |
| 📚 **Playlists & channels** | Browse YouTube videos, Shorts and live streams. Select across tabs, search loaded titles, or pick the latest ten. Playlists respect the preview limit in Settings. |
| ⚡ **Parallel downloads** | Up to 6 downloads at once. Low power mode limits concurrency and bandwidth. |
| 🧩 **Rich files** | Embed subtitles (including auto-generated), chapters, metadata and thumbnails. Strip sponsor segments with SponsorBlock. |
| 🔁 **Resilient** | Retries transient YouTube errors with backoff and can update yt-dlp in place, with no app restart. Download cookies from Safari, Chrome or Firefox for videos that need a login. |
| 💾 **Persistent queue** | Quit at any time. Unfinished items resume on next launch. |
| 🔄 **Auto-updates** | Signed in-app updates via [Sparkle](https://sparkle-project.org). |
| 🔒 **Private** | Everything stays on your Mac. No analytics, no telemetry. See [PRIVACY.md](PRIVACY.md). |

## Screenshots from 1.3

<table>
  <tr>
    <td width="42%" align="center" valign="top">
      <img src="docs/screenshots/menu-bar.png" alt="Menu bar popover with active and recent downloads"><br>
      <sub><b>Menu bar</b>: active downloads and your latest files, one click away</sub>
    </td>
    <td width="58%" align="center" valign="top">
      <img src="docs/screenshots/settings-general.png" alt="Settings: General"><br>
      <sub><b>Settings</b>: just the essentials up front</sub>
    </td>
  </tr>
  <tr>
    <td align="center" valign="top">
      <img src="docs/screenshots/settings-downloads.png" alt="Settings: Downloads"><br>
      <sub>Playlists, subtitles, embeds and SponsorBlock</sub>
    </td>
    <td align="center" valign="top">
      <img src="docs/screenshots/settings-advanced.png" alt="Settings: Advanced"><br>
      <sub>Concurrency, cleanup and the yt-dlp / ffmpeg engine</sub>
    </td>
  </tr>
</table>

<sub>Screenshots show <a href="https://studio.blender.org/films/">Blender open movies</a> (CC BY). The app UI is currently in Korean.</sub>

## Install

**Requirements:** macOS 14 Sonoma or later, on Apple Silicon or Intel.

1. Download `Reel.app.zip` from the [latest release](https://github.com/waylake/reel/releases/latest).
2. Unzip it and move `Reel.app` to `/Applications`.
3. The release build is ad-hoc signed (not notarized). The first time you launch it, **right-click → Open**, or run:

   ```bash
   xattr -dr com.apple.quarantine /Applications/Reel.app
   ```

Release builds include `yt-dlp` and `ffmpeg`, so you don't need anything else. Reel checks for updates automatically.

## Usage

| Action | How |
| --- | --- |
| Add the copied link | Press <kbd>⌘</kbd> <kbd>V</kbd> in the window or popover, or use the clipboard banner in the menu bar |
| Add several links | Paste several URLs, drop links or drag a `.txt` file onto the window. Review the selection before starting |
| Pause, resume, cancel, open, reveal | Use the row buttons, hover over a card or right-click an item |
| Open a finished file | Double-click its card |
| Open the main window | <kbd>⌘</kbd> <kbd>0</kbd>, or click **Completed** in the menu bar popover |
| Settings | <kbd>⌘</kbd> <kbd>,</kbd> |

### Presets

| Preset | What you get |
| --- | --- |
| Best quality (MP4) | Highest available quality, remuxed losslessly to MP4 |
| 1080p (compatible) | Capped at 1080p, H.264 preferred for playback anywhere |
| Audio · MP3 | Audio only, encoded to MP3 |
| Audio · M4A | Audio only, original AAC stream (no re-encode) |
| Original | Whatever the site serves, untouched |

### Troubleshooting

- **Downloads suddenly fail (HTTP 403, "page needs to be reloaded")**: open **Settings → Advanced → yt-dlp → Update**. YouTube changes often, and yt-dlp keeps up.
- **Age-restricted or members-only videos**: set **Settings → Downloads → Login cookies** to the browser you're signed in with.
- **"yt-dlp is required" banner** (source builds only): `brew install yt-dlp ffmpeg`.

## Build from source

```bash
brew install xcodegen yt-dlp ffmpeg
git clone https://github.com/waylake/reel.git
cd reel
xcodegen generate        # creates Reel.xcodeproj from project.yml
open Reel.xcodeproj      # then ⌘R
```

For a local preview alongside the installed app, run `./scripts/build-preview.sh` and open `build/Reel 2.app`. This build uses its own queue, preferences and download folder (`~/Movies/Reel Preview`). App updates are disabled in the preview. See [the interaction notes](docs/reel-2.md) for the paste and selection rules.

Run the tests:

```bash
xcodebuild test -project Reel.xcodeproj -scheme Reel -destination 'platform=macOS'
```

### Project layout

```
Reel/
├── ReelApp.swift     # App entry: menu bar extra, main window, settings
├── Views/            # SwiftUI views (cards, menu bar popover, settings)
├── Stores/           # @Observable state: queue, settings, clipboard, updater
├── Engine/           # yt-dlp process actor, argument builder, progress parser
├── Models/           # DownloadTask, DownloadOptions, presets, states
└── Support/          # Design tokens, formatting, AppKit bridges
```

The `DownloadEngine` actor runs `yt-dlp` and streams events to the `@MainActor` `QueueStore`. The queue is saved as JSON in `~/Library/Application Support/Reel/`. For details, see [CONTRIBUTING.md](CONTRIBUTING.md).

### Releasing

Push a `v*` tag. GitHub Actions builds the app, bundles `yt-dlp` and `ffmpeg`, signs the update with Sparkle's EdDSA key and publishes the zip and `appcast.xml` to GitHub Releases.

## Contributing

Bug reports, ideas and pull requests are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) and our [Code of Conduct](CODE_OF_CONDUCT.md) first. To report a security issue, follow [SECURITY.md](SECURITY.md).

## Acknowledgements

- [yt-dlp](https://github.com/yt-dlp/yt-dlp) does the downloading.
- [FFmpeg](https://ffmpeg.org) merges and converts the files.
- [Sparkle](https://sparkle-project.org) delivers the updates.
- [SponsorBlock](https://sponsor.ajay.app) provides the segment data.

## Disclaimer

Reel is a front end for yt-dlp. Download only content you have the right to download, and respect each site's terms of service and your local copyright law.

## License

[MIT](LICENSE.md) © 2026 waylake
