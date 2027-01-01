# Sun Reader — Software Requirements & Architecture Specification

## 1. Product Vision & Scope
Sun Reader is a local-first, cross-platform mobile e-book reader (Android & iOS) engineered as a fast, modern, bloat-free alternative to Moon+ Reader Pro. It avoids proprietary cloud lock-in, cluttered menus, and ads while preserving deep power-user customization through Material 3 progressive disclosure.

---

## 2. Functional Requirements

### 2.1 Library & File Ingestion
- **Supported Formats:** EPUB 2, EPUB 3 (reflowable & fixed-layout), CBZ (comics), and PDF.
- **Manual Import:** Import files via OS file picker (`file_picker`) and OS share-sheet intents (Android `ACTION_SEND` / `ACTION_VIEW`, iOS `UIActivity` / Open-In).
- **App-Private Vault:** Copy or move imported books, extracted cover thumbnails, and user-sideloaded fonts (`.ttf`/`.otf`) into app-private storage (`ApplicationSupportDirectory`) managed by `FileVault`.
- **Android Folder Watching (Optional):** Monitor user-selected local directories via Android SAF / `FileObserver` over a native `MethodChannel`/`EventChannel` to auto-import new files.
- **Metadata & Deduplication:** Extract title, authors, language, series, identifier, and cover; compute SHA-256 content hash for deduplication and cross-device sync matching.

### 2.2 Reflowable Reader (`flutter_readium`)
- Powered by native Readium Kotlin Toolkit (Android) and Readium Swift Toolkit (iOS) behind `ReflowableReaderAdapter`.
- **Granular Typography & CSS Overrides:**
  - Override publisher CSS (`publisherStyles = false` / `!important` user CSS injection) for:
    - Horizontal & vertical margins
    - Line height (`1.0`–`2.5`)
    - Paragraph spacing & first-line text indent
    - Text alignment / justification (`left`, `justify`, `start`) and CSS hyphenation (`auto`, `none`)
    - Font family selection including sideloaded `.ttf`/`.otf` fonts registered via `@font-face`
  - Persist reusable named `TypographyProfile` presets in SQLite.
- **Regex Text Cleanup (Advanced Drawer):** Optional ordered list of regex find/replace rules applied to chapter text before TTS or optional display cleanup (e.g., stripping watermarks, normalizing breaks).
- **Media Overlays & TTS:** Native Readium Media Overlays (SMIL audio-text sync) and sentence-segmented TTS with adjustable rate, pitch, and voice.

### 2.3 Fixed-Layout PDF Reader (`pdfrx`)
- Powered by PDFium (`pdfrx`) behind `PdfReaderAdapter`.
- **Capabilities:**
  - Smooth pinch-to-zoom, double-tap column zoom, and horizontal **zoom-locking** (lock horizontal pan to prevent accidental sideways drift while scrolling).
  - **Dark-Mode Color Inversion:** Non-destructive shader/color-matrix inversion (plus optional grayscale/contrast boost) for night reading without re-encoding PDF pages.
  - Text selection, copy, and highlight rectangle/text-range persistence.
  - Optional crop-margins mode (trim uniform white borders).

### 2.4 State, Bookmarks & Highlight Anchoring
- **Canonical Anchors:** All reading positions, bookmarks, and highlights store a serialized **Readium `Locator`** (including `href`, `type`, `locations.progression`, `locations.totalProgression`, `locations.position`, `locations.fragments` / **EPUB CFI**, and `text.highlight` / `before` / `after` context).
- For PDFs, locators store 1-based page index, normalized viewport coordinates / text offsets, and `totalProgression`.
- **Resilience:** Anchors survive font-size, margin, orientation, and device screen-size changes.
- **Conflict Resolution:** Every reading state, highlight, and bookmark carries a UTC `updatedAt` timestamp (and `deletedAt` tombstone for sync) using Last-Write-Wins (LWW) per annotation ID / furthest-or-latest rule for progress.

### 2.5 Power-User Reading Modes & Controls
- **E-Ink / High-Contrast Mode:** Global theme toggle that sets zero elevation, pure `#FFFFFF` / `#000000` high-contrast surfaces, disables page-turn animations, disables route transitions (`Duration.zero`), and strips gradients/shadows.
- **Warm / Blue-Light Overlay Filter:** Non-interactive hardware-composited `IgnorePointer` color overlay with configurable color temperature (amber/sepia) and opacity (`0%`–`60%`), active across both Readium and PDF views.
- **Tap Zones & Edge-Slide Gestures:**
  - Configurable 3x3 tap-zone grid mapping (Next Page, Previous Page, Toggle Chrome, Toggle Bookmark, Start TTS).
  - Vertical edge-slide gestures (e.g., left edge for screen brightness, right edge for warm-filter intensity or font size).
- **Auto-Scroll & Background TTS:**
  - Smooth pixel/line auto-scroll with configurable speed and pause-on-touch.
  - Background TTS integrated with `audio_service` for Android foreground notification and iOS Control Center / lock-screen playback controls.

### 2.6 Calibre & OPDS Integration
- Browse OPDS 1.2 (Atom/XML) and OPDS 2.0 (JSON) catalogs, including local **Calibre Content Server** instances (`http://<host>:8080/opds`) with optional Basic Auth.
- Search catalogs, inspect book metadata/covers, and stream downloads directly into `FileVault` + `AppDatabase`.

### 2.7 Serverless Sync Engine
- No mandatory backend server or user account.
- **Pluggable `SyncProvider` interface:**
  - **WebDAV Sync (Primary):** Reads/writes compact, book-keyed JSON state files (`/sun_reader/state/<book_sha256>.json` and `/sun_reader/library_index.json`) containing reading progress, bookmarks, highlights, and typography profile snapshots.
  - **Google Drive Sync (Optional):** Uses Drive REST API v3 `appDataFolder` scope for hidden app-scoped JSON state sync.
- Sync operates solely on lightweight JSON state (and optionally user-initiated book file sync) with ETag / `updatedAt` delta merging.

---

## 3. Non-Functional Requirements

| Category | Target |
| :--- | :--- |
| **Startup & Cold Open** | Library ready in `< 500 ms`; EPUB/PDF open to last locator in `< 1.2 s` on mid-tier devices. |
| **Offline-First** | 100% of core reading, search, annotation, TTS, and library features work with zero network access. |
| **Memory Footprint** | Bound PDF tile caches and Readium resource buffers so large 500+ MB PDFs/CBZs do not OOM on 3 GB RAM devices. |
| **Data Durability** | SQLite WAL mode via Drift; atomic writes for downloaded books and sync state; exportable JSON backup. |
| **Accessibility** | Dynamic text scaling for UI chrome, TalkBack/VoiceOver labels on all controls, and minimum `48x48 dp` touch targets. |
| **Privacy** | Zero analytics SDKs, zero ad networks, zero telemetry; network calls occur only on explicit OPDS or user-configured Sync actions. |

---

## 4. Architecture & Clean Layering

### 4.1 Feature-First Clean Architecture
```text
lib/
├── app/          # App root, MaterialApp theme wiring, GoRouter/Navigator routes, Riverpod root providers
├── core/         # Cross-cutting infrastructure: Drift DB, FileVault, Theme/E-Ink, Platform Channels, Errors
└── features/
    ├── library/  # Local shelf, book metadata, file/share/folder ingestion
    ├── reader/   # Unified ReaderEngine, Readium & pdfrx adapters, Locator/Annotation/Typography models, TTS
    ├── opds/     # OPDS catalog client & Calibre Content Server acquisition
    └── sync/     # Serverless SyncProvider contract + WebDAV & Google Drive implementations
```

### 4.2 Rendering Adapter Separation
- `ReaderEngine` defines the format-agnostic contract (`open`, `close`, `goToLocator`, `goForward`, `goBackward`, `locatorStream`, `search`, `applyTypography`, `dispose`).
- `ReflowableReaderAdapter` implements `ReaderEngine` via `flutter_readium` (EPUB 2/3, CBZ, Media Overlays, CSS injection).
- `PdfReaderAdapter` implements `ReaderEngine` via `pdfrx` (PDFium, dark-mode matrix inversion, zoom-lock, text selection).
- Presentation controllers (`ReaderController`) depend strictly on `ReaderEngine` abstractions, keeping UI decoupled from native SDK specifics.

### 4.3 Progressive Disclosure UI
- **Default Reader Chrome:** Top bar (Back, Title, Bookmark) + bottom bar (Progress slider, Chapter/TOC, Typography quick popover, Play TTS).
- **Advanced Drawer:** Collapsible drawer/sheet exposing publisher CSS force-override, custom CSS snippet, regex cleanup rules, tap-zone matrix editor, edge-gesture assignment, and hardware volume-key toggle.

---

## 5. Native Platform Design & Constraints

### 5.1 Android (Kotlin)
- **`MainActivity`:** Must extend `FlutterFragmentActivity` (required by Readium's Android Fragment-based navigator).
- **Build Configuration (`android/app/build.gradle.kts`):**
  - `minSdk = 25` (required by `flutter_readium` / Readium Kotlin Toolkit)
  - `isCoreLibraryDesugaringEnabled = true` with `com.android.tools:desugar_jdk_libs:2.1.5`
  - Foreground service permissions (`WAKE_LOCK`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`) for background TTS.
- **Volume-Key Interception (`MethodChannel` + `EventChannel`):**
  - Channel names: `dev.sunreader/hardware_keys` (control) and `dev.sunreader/hardware_keys_events` (key stream).
  - `MainActivity.dispatchKeyEvent(KeyEvent)` intercepts `KEYCODE_VOLUME_UP` and `KEYCODE_VOLUME_DOWN` *only* when the Dart reader explicitly enables capture (`setVolumeKeyInterception(enabled: true)`), emitting `"volume_up"` / `"volume_down"` events on `ACTION_DOWN` (handling long-press repeat gracefully) and suppressing system media volume UI (`return true`).
  - When TTS/Audio is actively playing, interception automatically yields or remains optional so users can still adjust audio volume.
- **Local Folder Watching (`MethodChannel` + `EventChannel`):**
  - Channel names: `dev.sunreader/folder_watcher` and `dev.sunreader/folder_watcher_events`.
  - Uses Android Storage Access Framework (`ACTION_OPEN_DOCUMENT_TREE` persisted URI permissions) + `WorkManager` / `FileObserver` (for accessible paths) to detect newly added `.epub`, `.pdf`, `.cbz` files and push URIs to Dart for background ingestion.

### 5.2 iOS (Swift) & Platform Differences
- **Sandboxed File Imports Only:** iOS prohibits broad background filesystem scanning outside the app container. Users import books via `UIDocumentPickerViewController` (`file_picker`), Files app "Open In", or an optional Share Extension—no `folder_watcher` background scanning is available; the iOS `folder_watcher` channel reports `unsupported`.
- **Hardware Volume Button Restrictions:** Apple's App Store Review Guidelines (and iOS API design) strictly forbid repurposing physical volume buttons for non-volume actions such as page turning (private `AVSystemController` / `MPVolumeView` hacks risk App Store rejection and interfere with audio/accessibility). Therefore:
  - The iOS `hardware_keys` channel returns `isSupported() -> false`.
  - The Settings/Advanced UI hides or marks Android-only the "Volume Keys Turn Pages" option on iOS, offering tap zones, edge gestures, Bluetooth keyboard arrow keys (`Shortcuts` / `Focus`), and external Bluetooth page-turner HID events instead.
