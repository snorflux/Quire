# Quire

A modern, local-first, bloat-free cross-platform e-book reader for Android and iOS—built with Flutter as a quiet, editorial alternative to Moon+ Reader Pro.

## Overview

Quire pairs tactile, print-inspired typography with deterministic annotation anchoring and zero mandatory cloud lock-in:

- **Quiet Printed Book Aesthetic:** Warm cotton-paper (`Paper`, `Sepia`, `Night`, and zero-animation `E-Ink`) themes synced globally across the Shelf, Ledger, floating frosted-paper reader HUD, and sheets.
- **Reflowable Engine (`flutter_readium`):** EPUB 2/3, CBZ comics, Media Overlays, and Readium TTS backed by native Readium Kotlin (Android) and Swift (iOS) toolkits.
- **Fixed-Layout PDF Engine (`pdfrx`):** Fast PDFium rendering with text selection, highlights, dark-mode color inversion, and horizontal zoom-locking.
- **Tactile Page Turns & Hardware Control:** Interactive Google Play Books–style 3D page curl (`Curl`, `Slide`, `Off`), toggleable Android WebView hardware acceleration, subtle paper grain, and two-page landscape binding gutter.
- **Granular Typography & Typeface Vault:** Force-override publisher CSS (margins, line height, paragraph spacing, indents, alignment, hyphenation, custom CSS, regex text cleanup) plus offline Google Fonts downloads and `.ttf`/`.otf` sideloading.
- **Library Organization & Import:** Multi-file and SAF folder batch import, OPF/PDF cover & series extraction, Shelf cover grid, typographic Ledger list, and scalable Author/Series directories with A–Z jump strips.
- **Local-First Storage (`drift`):** Embedded SQLite for metadata, Readium Locator / EPUB CFI progress, highlights, margin notes, bookmarks, and typography profiles.
- **Calibre & OPDS + Serverless Sync:** Browse/download OPDS 1.2/2.0 catalogs (including local Calibre Content Server), sync JSON state over **WebDAV** or optional **Google Drive** (`appDataFolder`), and watch local folders on Android.
- **Background Read Aloud:** `flutter_tts` + `audio_service` with lock-screen media controls and customizable system voices, rate, and pitch.

---

## Tech Stack

| Layer | Technology | Purpose |
| :--- | :--- | :--- |
| **UI & State** | Flutter (Dart 3.14+, `material_ui`), `flutter_riverpod` | Feature-first reactive architecture & `SunReaderTheme` |
| **EPUB / CBZ / TTS** | `flutter_readium` | Native Readium toolkits behind `ReflowableReaderAdapter` |
| **PDF** | `pdfrx` (PDFium) | Fixed-layout rendering, inversion, zoom-lock via `PdfReaderAdapter` |
| **Persistence** | `drift`, `drift_flutter`, `path_provider` | Local SQLite + app-private book/cover/font vault |
| **Catalog & Sync** | `http`, `xml`, `file_picker`, `archive` | OPDS Atom/XML parsing, WebDAV/Drive JSON sync, metadata extraction |
| **Background Audio** | `flutter_tts`, `audio_service` | Background TTS with OS lock-screen media controls |
| **Native Channels** | Kotlin (`AudioServiceFragmentActivity`), Swift | Native 3D page-curl overlay, WebView CSS/HW accel, volume keys, SAF folder watch |

---

## Local Development Setup

### Prerequisites
- Flutter SDK `>= 3.50.0` (Dart `>= 3.14.0`)
- **Android:** Android Studio / SDK 37+, JDK 17+, `minSdk 25`, `compileSdk 37`
- **iOS:** macOS with Xcode 16+, CocoaPods, iOS `15.0+` deployment target

### Setup Steps
1. **Install dependencies:**
   ```bash
   flutter pub get
   ```
2. **Generate Drift database code (if modifying tables):**
   ```bash
   dart run build_runner build --delete-conflicting-outputs
   ```
3. **Android notes (pre-configured in `android/`):**
   - `MainActivity` extends `AudioServiceFragmentActivity` (compatible with both Readium fragments and `audio_service`).
   - Core library desugaring is enabled in `android/app/build.gradle.kts` (`minSdk = 25`, `compileSdk = 37`).
   - Foreground service media permissions and document view/send intents are declared in `AndroidManifest.xml`.
4. **iOS notes:**
   - Run `cd ios && pod install` on macOS before `flutter run`.
   - Volume-button interception and broad directory watching are intentionally unsupported on iOS due to App Store / sandbox restrictions (see `REQUIREMENTS.md`).
5. **Run & Verify:**
   ```bash
   flutter analyze
   flutter test
   flutter run
   ```
6. **Build Release APKs:**
   ```bash
   flutter build apk --release --split-per-abi
   ```

---

## Architecture & Milestones

See [REQUIREMENTS.md](REQUIREMENTS.md) for the full functional and architectural specification.

- **Core Architecture:** Clean feature-first layout (`lib/features/{library,reader,opds,sync}` + `lib/core/{platform,storage,theme,widgets}`)
- **Library & Import:** EPUB/CBZ/PDF metadata & cover extraction, SAF folder batch import, Author/Series directory, Google Fonts & local font vault
- **Reading Canvas:** Zero-chrome immersive mode, frosted floating HUD pills, `PageCurlOverlayView`, custom CSS & regex pipeline, tap zones, edge gestures, E-Ink mode
- **Annotations & TTS:** Locator/CFI highlights & margin notes, bookmarks, in-book search, Media Overlays, background TTS
- **OPDS & Sync:** OPDS catalog browser, WebDAV & Google Drive `appDataFolder` LWW+tombstone sync, Android watched folder
