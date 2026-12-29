# NotchFlow

A native macOS **Dynamic Island** utility built in Swift + SwiftUI + AppKit for MacBook Pro (macOS 14 Sonoma & macOS 15 Sequoia), with smooth spring animations, ambient tab lighting, and everyday productivity tools tucked cleanly into your notch.

## Features

- **MacBook Pro Notch Dynamic Island**
  - Floats seamlessly around your MacBook Pro camera notch (or top-center pill on non-notched displays) without stealing window focus.
  - Smooth spring morphing, matched-geometry sliding tabs, and subtle dynamic ambient glow that adapts to each tool.
  - Expands on hover, click, or dragging files toward the notch, and supports pinning open.
- **Apple Music Controls & Real-Time Synced Lyrics**
  - Live album art, track info, interactive scrubber, transport controls, and Apple Music volume slider.
  - **Live Lyrics Ticker right under the notch** even when collapsed (toggleable).
  - Auto-scrolling karaoke-style synced lyrics via **LRCLIB** (with local cache & Apple Music embedded fallback). Click any lyric line to seek Apple Music straight to that moment, plus `-0.5s` / `+0.5s` sync offset adjustments.
- **Temporary File Shelf & In-Notch File Converter**
  - **Shelf**: Drag & drop files, screenshots, images, or text snippets onto the notch; preview QuickLook thumbnails, AirDrop/Share, or drag them straight back out into any app.
  - **Convert in the Notch**: Drop images or PDFs to convert between **JPG**, **PNG**, **HEIC**, and **PDF**. Pick **quality** (20–100%) and **size** (`Original`, `75%`, `50%`, `1920px`, `1280px`), merge multiple images into one PDF, and save straight to `~/Downloads` with one-click **Show in Finder**.
- **Monitor Control & Quick Display Utilities**
  - **Built-in Display Brightness** (native CoreDisplay) and **System Sound Volume** (CoreAudio + Mute).
  - **External Monitor Brightness** via **Apple Silicon DDC/CI** (`IOAVService`) with automatic **Software Dimming** fallback (and manual mode toggle per monitor).
  - One-click **Keep Awake (Caffeine)**, **Dark Mode**, and **Night Shift** toggles.
- **Clipboard History (with Live Colour Swatches)**
  - Remembers **text, links, colours (`#HEX`, `RGB`, `RGBA`, `HSL`), images, and files** while automatically ignoring password managers (`ConcealedType` / `TransientType`).
  - Live glowing color swatches with one-click **HEX** / **RGB** copy pills, instant search, category filters, and pinning.
- **Screen Time Tracker**
  - Breaks your day down **by app and by category** (Coding, Browsing, Communication, Media, Productivity, Design, Other) with automatic idle pause.
  - **Daily** view with an animated category donut chart + **Weekly (7-day)** view with an animated bar chart and daily average.
- **Live Currency Converter**
  - Instant conversion across 16 major currencies (including **HKD, USD, JPY, CNY, EUR, GBP, TWD, KRW, SGD, AUD, CAD, CHF** and more) with live cached exchange rates, animated currency swap, and a one-click copy multi-currency quick board.

## Download & Install (Pre-built `.dmg` / `.app`)

1. Open the **[Releases](../../releases)** page (or the latest **Actions → Build NotchFlow (macOS)** workflow artifacts) and download **`NotchFlow.dmg`** (or `NotchFlow.zip`).
2. Open `NotchFlow.dmg` and drag **`NotchFlow.app`** into **`Applications`**.
3. Because the app is ad-hoc signed (no paid Apple Developer ID), the first time you open it:
   - Right-click `NotchFlow.app` → **Open**, or run:
     ```bash
     xattr -dr com.apple.quarantine /Applications/NotchFlow.app
     open /Applications/NotchFlow.app
     ```
4. When prompted by macOS, allow **Automation** access to **Music** (for now-playing & playback controls) and **System Events** (for Dark Mode toggle).

## Build Locally on Your MacBook Pro

Requires macOS 14+ and Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/fawdsdd/NotchFlow.git
cd NotchFlow

# Build & package NotchFlow.app, NotchFlow.dmg, and NotchFlow.zip in ./dist/
make bundle

# Launch the packaged app (or open dist/NotchFlow.dmg)
open dist/NotchFlow.app
```

Or open `Package.swift` directly in **Xcode** and press **Run (`⌘R`)**.
