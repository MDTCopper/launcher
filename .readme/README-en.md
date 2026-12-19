<p align="center">
  <img src="../assets/images/copper.png" alt="Copper Launcher" width="96">
</p>

<h1 align="center">Copper Launcher</h1>

<p align="center">
  A multi-platform third-party launcher for <a href="https://github.com/Anuken/Mindustry">Mindustry</a>, built with <strong>Flutter</strong><br>
  <sub>Multi-version isolation · Android ART Wrapper · Mods &amp; Maps · Delta Cloud Saves &amp; Relay · Custom Copper UI</sub>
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
  <img src="UI-demo.png" alt="Copper Launcher interface preview" width="900">
</p>

## Supported Platforms

| Platform | Status |
|:--|:--|
| **Windows** | Fully supported (Setup installer &amp; portable Zip, in-app auto-updater, system tray, launch script export) |
| **Linux** | Fully supported (AppImage &amp; tar.gz, in-app auto-updater) |
| **macOS** | Fully supported (source builds / dmg packaging) |
| **Android** | Fully supported. Integrates **Copper ART Wrapper** to run desktop JARs and imported local APKs with automatic first-launch setup and foreground background downloads |
| **iOS** | Not supported due to platform restrictions and inability to run Java mods |

## Core Features

### Version Management & Diagnostics

- **Multi-Version Isolation**: Manage multiple Mindustry installations side by side with isolated saves and settings
- **Era Grouping & Offline Snapshot**: Organized into Modern / Classic / Legacy eras with capability notes; ships with a bundled version snapshot for offline browsing
- **Flexible Sources**: Download specific builds or BE previews, detect Steam installations, and import local JAR / APK files
- **Playtime & Crash Diagnosis**: Tracks playtime and last launch, diagnoses crash logs with mod attribution rules, and exports standalone `.bat` / `.sh` scripts on desktop

### Launch & Runtime

- **Automatic Java Management (Desktop)**: Manage multiple Java runtimes, auto-download from Adoptium when missing, and match compatible versions (Java 8 for legacy builds)
- **Smart Heap Sizing**: Customize JVM arguments or auto-estimate heap memory from available RAM and enabled mod sizes
- **Android ART Wrapper**: Runs desktop JARs and local APKs on Android without manual Java setup
- **Desktop Polish**: System tray minimization with auto-restore on game exit, plus single-instance window focus

### Mods, Maps & In-Game Settings

- **Mod Center**: Browse and download from the official MindustryMods repository (jar / zip / source fetch for non-Java mods), with dedicated **CopperModLoader** support
- **Reliable Toggling & Batch Tools**: Syncs both game settings and file extensions when enabling/disabling mods; supports multi-select, drag-select, search/filter, and desktop drag-and-drop import
- **Map Browser**: Built-in `mindustry.top` map discovery, search, and one-click download
- **Visual Game Settings**: Reads `settings.bin` baselines directly, with cross-category search, per-item override, one-click reset, and import from another version

### Cloud Saves & Multiplayer

- **Delta Cloud Sync**: Integrated with MDTBBS accounts for incremental cloud save uploads and pulls
- **Cross-Device Format Sync**: Automatically resolves and converts/fills JAR and APK binaries plus mod dependencies across desktop and Android
- **Friends & Relay Multiplayer**: Built-in friend list, presence, invites, relay multiplayer, and pre-launch multiplayer username override

### Networking & Auto-Update

- **Unified Download Engine**: Multi-threaded chunked downloads, resume support, speed limits, GitHub token injection, and 3 proxy modes (system / custom / off)
- **GitHub Mirror Ranking**: Measures latency and auto-fails over separately for `github.com`, `raw`, and `api` endpoints, with custom mirror support
- **Fast CDN & Verification**: Supports MDTBBS high-speed CDN downloads with SHA-256 verification
- **In-App Auto-Updater**: Built-in update support for Windows (Setup / Zip) and Linux (AppImage / tar.gz)

### Custom Copper UI System

- **Mineral Themes & Dynamic Seed**: Copper, Titanium, Thorium, and Plastanium themes + HCT seeded palette, with dark / light / follow-system modes
- **Dynamic Geometric Backgrounds**: Drifting Grid, Hex Lattice, Contour Field, and Starfield Drift with route-transition pulse boost
- **Custom Components & Motion**: Press-rebound buttons, frosted panels, staggered stage transitions, 3×3 dot-matrix loader, floating launch dock / corner pod, and centralized task drawer

## Building from Source

Requires **Flutter** (Dart SDK `^3.11.5`). Desktop targets must be built on their respective host OS.

```bash
flutter pub get
flutter run -d windows     # dev run (use -d linux / -d macos on other hosts)
flutter test               # unit tests
flutter analyze --no-pub --no-fatal-infos lib/ test/
```

For release builds and packaging, use `tool/build_release.dart`:

```bash
dart tool/build_release.dart --version 0.2.0 --channel alpha --bump --platform windows,android --package both
```

- Targets: `windows` / `android` / `linux` / `macos` (incompatible host targets are skipped automatically)
- Artifacts land in `build/dist/` (Windows Zip / Setup, Linux AppImage / tar.gz, macOS dmg)
- Dynamic remote data (version snapshot, GitHub mirrors, per-version settings adapter tables) lives in `remote/` and refreshes over bundled copies at startup

## Acknowledgements

- **PCL2**, **LauncherX**, and **HMCL** for UI design, task system, and backend architecture inspiration
- **wayzer** for map resources (`mindustry.top`)
- **MDTBBS** for high-speed download nodes, account, cloud save, and multiplayer services
- **GitHub mirror maintainers**

## Help Wanted

The **Blueprint Center** UI is ready, but still needs a reliable public data source for blueprint listing, search, and downloads (similar to MindustryMods and `mindustry.top`). If you operate or know of such a service, please open an issue.
