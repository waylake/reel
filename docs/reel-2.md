# Reel 2 interaction notes

December 2026 · macOS 14 and later

## Paste and review

| Input | First screen | What starts a transfer |
| --- | --- | --- |
| Single video | A new row with progress and controls | ⌘V uses the default preset and folder. ⇧⌘V opens a one-time review. |
| YouTube video with a list parameter | A choice between the video and its playlist | Confirm the current video or select playlist entries. The setting controls the initial view. |
| Playlist | A searchable list with the first page selected | Confirm the displayed selection count. The preview limit is in Downloads settings. |
| Channel | Videos, Shorts or Live, with no initial selection | Pick items across tabs or use the first ten results. Confirm the total across tabs. |
| Several URLs or a text file | One checklist for individual videos and a review for each collection | Confirm, skip or cancel each review. |

The search field filters loaded entries. Selection survives filtering. For a large channel, load another page or request all entries in the current tab. Loading more never starts a download. Cancel closes the review. Only confirmed tasks enter the persistent queue. Active copies of the same YouTube video are skipped across URL variants.

## Mac interaction references

- [Apple, Designing for macOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-macos) and [Modernize your AppKit app, WWDC26](https://developer.apple.com/videos/play/wwdc2026/289/) informed the resizable workspace and the inline selection panel.
- [Apple, Materials](https://developer.apple.com/design/human-interface-guidelines/materials) informed the separation of the translucent window, content and system controls. Reduce Transparency uses the window background color.
- [Downie, Download Options](https://software.charliemonroe.net/help/downie/?article=options) informed the direct single-video path and one-time overrides.
- [Transmit, Transferring files](https://help.panic.com/transmit/transmit5/transfers/) informed the per-transfer controls. [Raycast, Action Panel](https://manual.raycast.com/action-panel) informed the shortcuts and contextual actions.
- [yt-dlp options](https://github.com/yt-dlp/yt-dlp#video-selection) document the item ranges used for preview pages.
