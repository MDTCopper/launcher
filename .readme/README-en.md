<p align="center">
  <img src="../assets/images/copper.png" alt="Copper Launcher" width="96">
</p>

<h1 align="center">Copper Launcher</h1>

<p align="center">
  A multi-platform third-party launcher for <a href="https://github.com/Anuken/Mindustry">Mindustry</a>, built with <strong>Flutter</strong><br>
  <sub>Multi-Version Isolation &amp; In-Place Conversion · Android ART / Bridge Dual Backend · Mods &amp; Maps · Cross-Device Delta Cloud Saves · Custom Copper UI</sub>
</p>

<p align="center">
  <a href="https://mdtcopper.github.io/launcher/">Website</a> ·
  <a href="https://github.com/MDTCopper/launcher/releases">Releases</a> ·
  <a href="https://github.com/MDTCopper/launcher/issues">Issues</a> ·
  <a href="https://github.com/MDTCopper/loader">Copper Loader</a> ·
  <a href="../README.md">中文</a> / <strong>English</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-Multi--Platform-C8A06E?style=flat-square&logo=flutter&logoColor=white" alt="Flutter">
  <img src="https://img.shields.io/badge/Dart-%5E3.11.5-5C5C5C?style=flat-square&logo=dart&logoColor=white" alt="Dart">
  <img src="https://img.shields.io/github/license/MDTCopper/launcher?style=flat-square&color=6BAA6B" alt="License">
  <img src="https://img.shields.io/github/v/release/MDTCopper/launcher?include_prereleases&style=flat-square&color=D9A64A&label=build" alt="Release">
</p>

> [!WARNING]
> **Under active development**: features and UI are still evolving rapidly. No stable release yet.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: light)" srcset="../website/public/screenshots/home-light.png">
    <img src="../website/public/screenshots/home-dark.png" alt="Copper Launcher Home Dashboard: modular board cards, drifting grid background, and floating launch dock" width="920">
  </picture>
</p>

## UI Showcase

| Version Manager (Isolated Directories &amp; Eras) | Release Catalog (193 Offline Snapshot Builds) |
| :---: | :---: |
| <img src="../website/public/screenshots/versions.png" alt="Version Manager" width="460"> | <img src="../website/public/screenshots/download.png" alt="Release Catalog" width="460"> |

| Mod Manager (Dual-Track Toggle &amp; Batch Actions) | Visual Game Settings (`settings.bin` Editor) |
| :---: | :---: |
| <img src="../website/public/screenshots/mods.png" alt="Mod Manager" width="460"> | <img src="../website/public/screenshots/game-settings.png" alt="Visual Game Settings" width="460"> |

| Mineral Themes &amp; Dynamic Backgrounds (Titanium + Hex) | Adaptive Portrait Shell (Floating Bottom Nav) |
| :---: | :---: |
| <img src="../website/public/screenshots/settings.png" alt="Titanium Theme & Hex Lattice" width="540"> | <img src="../website/public/screenshots/mobile.png" alt="Android Portrait UI" width="195"> |

## Supported Platforms

| Platform | Status |
| :--- | :--- |
| **Windows** | Fully supported. Ships Setup installer &amp; portable Zip with in-app auto-updater, system tray, desktop shortcuts, and background cloud sync proxy |
| **Linux** | Fully supported. Ships `AppImage` &amp; `tar.gz` with in-app auto-updater |
| **Android** | Fully supported. Dual-backend runtime: **Copper ART Wrapper** (native ART execution of imported/installed APKs with isolated saves) and **Android Bridge** (multi-JRE + ANGLE for desktop JARs &amp; CopperModLoader), plus in-app APK updater and foreground download service |
| **macOS** | Source builds &amp; `dmg` packaging scripts available, but unverified on real hardware and excluded from preview releases |
| **iOS** | Not supported due to platform restrictions and inability to run Java mods |

## Core Features

### Version Management, In-Place Conversion & Isolation Guards
- **Multi-Version Isolation**: Organize multiple Mindustry installations across folders — Official, Bleeding Edge, Classic/Legacy eras, Steam auto-detection &amp; wake, plus local `.jar` / `.apk` import
- **In-Place Version Update &amp; Conversion**: Dedicated conversion wizard with read-only pre-flight checks (downgrade &amp; Official ↔ BE save risks, v126 directory migration, CopperLoader &amp; mod compatibility), optional pre-conversion backup, and automatic mod replacement or disabling
- **Isolation Guards &amp; Offline Snapshot**: Mandatory isolation for BE and CopperLoader instances, pre-launch warnings for shared-dir upgrades/downgrades, and a bundled offline catalog of historical releases
- **Playtime &amp; 34 Crash Diagnosis Rules**: Tracks playtime and last launch; collects crashes across desktop, Android Bridge, CopperLoader, and ART with mod attribution and a built-in crash log viewer

### Desktop & Android Runtime Backends
- **Automatic Java Management (Desktop)**: Manage multiple runtimes, auto-download from Adoptium when missing, match compatible Java versions by era, auto-estimate heap memory, and launch quietly via desktop shortcuts
- **Android Dual Backend (ART Wrapper + Bridge)**:
  - **ART Wrapper**: Extract already-installed Mindustry APKs or import local APKs to run natively on ART with full save isolation and APK signature verification
  - **Android Bridge (JVM)**: Manage multiple JRE variants and ANGLE graphics libraries with per-instance overrides to run desktop `.jar` builds and CopperModLoader
  - **Body Format Tags &amp; In-Place Conversion**: Tags `.jar` instances on Android and supports in-place `JAR ↔ APK` conversion while preserving saves and cloud bindings
- **Mobile Polish**: High refresh-rate picker, decoupled launcher/game orientation with landscape lock, foreground service for background downloads, and trimmed storage permissions via SAF

### Mod Center, Maps & Visual Game Settings
- **Data-Index Mod Center**: Powered by [`mindustry-data-index`](https://github.com/MDTCopper/mindustry-data-index) with version-range compatibility badges, heat/download sorting, silent update checks, and batch updates
- **Local Mod Tools &amp; CopperLoader**: Card/list views, multi-select floating dock (toggle/update/export/share/delete), drag-in import, Windows native drag-out, live directory watching, per-instance CopperLoader version picking, and a `--vanilla` mode toggle
- **Maps &amp; Visual Game Settings**: Built-in `mindustry.top` map browser; data-driven `settings.bin` editor with cross-category search, per-item override switches, one-click import, and full keybind capture (with Windows IME detachment)

### Cross-Device Delta Cloud Saves & Multiplayer
- **File-Level Delta Cloud Sync**: MDTBBS account integration (PKCE OAuth), per-data-directory bindings, incremental upload/restore, snapshot rollback, automatic pre-restore backups, conflict handling, and missing-mod auto-fill
- **Cross-Device Format Semantics**: Cloud slots distinguish desktop vanilla (`[pc·jar]`), mobile APK (`[apk]`), mobile Bridge JAR (`[jar]`), and CopperLoader (`[jar+copper]`) so PC and Android sync cleanly without overwriting each other's format preference
- **Friends &amp; Relay Multiplayer**: Account drawer (Account / Friends / Cloud / Notices), room hosting, join codes, friend invites, relay multiplayer, and lightweight sync-proxy handover on shortcut launch

### Networking & Multi-Platform Auto-Update
- **Unified Download Engine (`CopperIO`)**: Multi-threaded chunked downloads, resume, throttling, 3-mode proxy, independent GitHub mirror ranking for `github` / `raw` / `api`, and MDTBBS CDN acceleration with SHA-256 verification
- **Update Channels &amp; Self-Updater**: Switchable Release / Beta / Alpha channels, severity-aware auto-check policies with snooze menu, and in-app self-update on Windows (Setup / Zip), Linux (`AppImage` / `tar.gz`), and Android (APK)

### Custom Copper UI System
- **Mineral Themes &amp; Dynamic Backgrounds**: Copper, Titanium, Thorium, and Plastanium HCT seeded themes, Dark/Light/System modes (plus Android 12+ dynamic colors), 4 stage-synced geometric backgrounds, and custom `CopperIcons`
- **Adaptive Layout &amp; Localization**: Modular draggable Home Board, 3-style floating Launch Dock, portrait floating bottom navigation island, centralized task drawer, default Skia desktop rendering, and hot in-app Chinese / English switching

## Building from Source

Requires **Flutter** (Dart SDK `^3.11.5`). Desktop targets must be built on their respective host OS.

```bash
flutter pub get
flutter run -d windows     # dev run (use -d linux / -d macos / -d android as needed)
flutter test --no-pub      # unit & widget tests
flutter analyze --no-pub --no-fatal-infos lib/ test/
```

For release builds and packaging, use `tool/build_release.dart` (enforces the full `flutter test` gate by default):

```bash
dart tool/build_release.dart --version 0.5.0 --channel alpha --seq 1 --bump --platform windows,android --package both
```

- Targets: `windows` / `linux` / `android` / `macos` (incompatible host targets are skipped automatically)
- Artifacts land in `build/dist/` (Windows Zip / Setup, Linux AppImage / tar.gz, Android split-ABI APKs)
- Remote metadata (version snapshot, GitHub mirrors, settings adapter tables) lives in `remote/` and refreshes over bundled copies at startup

## Acknowledgements

- **PCL2**, **LauncherX**, and **HMCL** for UI interaction, task system, and backend architecture inspiration
- **wayzer** for map resources (`mindustry.top`)
- **MDTBBS** for high-speed CDN nodes, account, cloud save, and multiplayer services
- **GitHub mirror maintainers**

## Help Wanted

- **Blueprint Data Source**: The Blueprint Center needs a stable public API/index for blueprint listing, search, and downloads (similar to MindustryMods and `mindustry.top`).
- **Android APK Download Source**: The ART Wrapper backend currently relies on local or extracted installed APKs and needs a reliable online APK download source.

If you maintain or know of suitable sources, please open an issue.
