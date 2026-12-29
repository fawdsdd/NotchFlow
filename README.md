# NotchFlow

A native macOS **Dynamic Island** utility built in Swift + SwiftUI + AppKit for MacBook Pro (macOS 14 Sonoma & macOS 15 Sequoia).

## Features

- **MacBook Pro Notch Dynamic Island**
  - Floats cleanly around your MacBook Pro notch (or top-center pill on non-notched displays) without stealing window focus.
  - Expands smoothly on hover, click, or when dragging files toward the notch.
  - Pin open anytime, or toggle visibility from the menu bar companion icon.
- **Apple Music Controls & Real-Time Synced Lyrics**
  - Live album art, track metadata, interactive scrubber, playback controls, and Apple Music volume slider.
  - **Live Lyrics Ticker right under the notch** even when the island is collapsed (toggleable).
  - Full auto-scrolling karaoke-style synced lyrics inside the expanded island — powered by **LRCLIB** with local disk caching and Apple Music embedded lyrics fallback.
  - **Click any lyric line** to jump Apple Music straight to that timestamp, plus `-0.5s` / `+0.5s` sync offset buttons.
- **Temporary File Shelf**
  - Drag files, screenshots, images, or text snippets straight onto the notch — the island auto-expands to the Shelf tab.
  - QuickLook thumbnails, drag files back out into any app, AirDrop / Share button, Open, Reveal in Finder, or Clear All.
- **Monitor Control & Quick Display Utilities**
  - **Built-in Display Brightness** (native CoreDisplay) and **System Volume** (CoreAudio + Mute).
  - **External Monitor Brightness** via **Apple Silicon DDC/CI** (`IOAVService`) with automatic **Software Dimming** fallback (and manual toggle per monitor).
  - One-click **Keep Awake (Caffeine)**, **Dark Mode**, and **Night Shift** toggles.
- **Clipboard History**
  - Automatically tracks copied text, URLs, images, and files while ignoring password managers (`ConcealedType` / `TransientType`).
  - Instant search, category filters, pinning, image previews, and one-click copy back.

## Download & Install (Pre-built `.app`)

1. Open the **[Releases](../../releases)** page (or the latest **Actions → Build NotchFlow (macOS)** workflow artifact) and download `NotchFlow.zip`.
2. Unzip `NotchFlow.zip` and drag `NotchFlow.app` into `/Applications`.
3. Because the app is ad-hoc signed (no paid Apple Developer ID), the first time you open it:
   - Right-click `NotchFlow.app` → **Open** (or run `xattr -dr com.apple.quarantine /Applications/NotchFlow.app` in Terminal), then launch it.
4. When prompted by macOS, allow **Automation** access to **Music** (for now-playing & playback controls) and **System Events** (for Dark Mode toggle).

## Build Locally on Your MacBook Pro

Requires macOS 14+ and Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/fawdsdd/NotchFlow.git
cd NotchFlow

# Build & package NotchFlow.app in ./dist/NotchFlow.app
make bundle

# Open the packaged app
open dist/NotchFlow.app
```

Or open `Package.swift` directly in **Xcode** and hit **Run (`⌘R`)**.
