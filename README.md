# ReelPod

ReelPod is a local-first video library and player for macOS and iOS. It scans your own folders, helps you organize and rediscover clips, and plays them with native playback engines inside a plugin-driven application built on LumiFactory.

📖 English | [中文版](README_zh.md)

[![Swift](https://img.shields.io/badge/Swift-6.0+-orange.svg)](https://swift.org)
[![macOS](https://img.shields.io/badge/macOS-15.0+-blue.svg)](https://developer.apple.com/macos/)
[![iOS](https://img.shields.io/badge/iOS-18.0+-lightgrey.svg)](https://developer.apple.com/ios/)
[![License](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![Latest release](https://img.shields.io/github/v/release/CofficLab/ReelPod?label=release&color=blue)](https://github.com/CofficLab/ReelPod/releases)

## Features

- **Folder-based library** — point ReelPod at local folders and keep video metadata, tags, ratings, and playback progress next to your files.
- **Scene-gated video UI** — the video library takes over the main window while the scene is active and restores the shared shell when it is not.
- **Organization tools** — search, scopes, folders, tags, favorites, sorting, grid/list layouts, an inspector, and a continue-watching queue.
- **Overlay player** — a resizable player overlay with resume position, queue navigation, playback speed, and a mini player.
- **Native playback engines** — FFmpeg/mpv through MPVKit on macOS, and AVPlayer plus a Hardware HEVC path on iOS.
- **Shared LumiFactory shell** — toolbar, settings, plugin lifecycle, about, and theme infrastructure come from the shared host instead of app-specific copies.

## Download

Download the latest release from the [Releases](https://github.com/CofficLab/ReelPod/releases) page.

## Architecture

```mermaid
graph TB
    APP[ReelPodApp<br/>App entry]
    FL[LumiFactory<br/>Host manifest + kernel bootstrap]
    K[KernelCore<br/>Provider registry + plugin lifecycle]
    PF[Provider* packages<br/>Shared capability contracts]
    PL[Plugin* packages<br/>Video features]
    UI[WorkbenchRootView + LumiUI<br/>Shared shell and design system]

    APP --> FL
    FL --> K
    FL --> PF
    FL --> PL
    K --> PF
    K --> PL
    FL --> UI
    PL --> UI
```

- **ReelPodApp** is the application entry point. [`ReelPodManifest`](ReelPodApp/ReelPodManifest.swift) declares the host identity, plugins, storage, and scene wiring; [`ReelPodHostProviders`](ReelPodApp/ReelPodHostProviders.swift) registers the app-domain providers.
- **LumiFactory** assembles the shared root view, settings window, plugin lifecycle, and platform scenes.
- **KernelCore** provides typed provider registration/resolution and plugin lifecycle management.
- **Provider packages** define contracts for video repositories, playback, scenes, plugins, and storage.
- **Plugin packages** implement the video library, repository scanner, and playback engines.
- **WorkbenchRootView and LumiUI** provide the shared toolbar, content area, and design system.

### Video stack

The video feature set is shared with Cisum and split into three plugins:

- [`PluginVideoRepository`](Packages/PluginVideoRepository) — scans folders, persists metadata, and exposes `VideoRepositoryProviding`.
- [`PluginVideoLibrary`](Packages/PluginVideoLibrary) — contributes the scene-gated library page and the macOS player overlay.
- [`PluginVideoPlayback`](Packages/PluginVideoPlayback) — selects the playback engine and exposes `VideoPlaybackProviding`.

All three are host-required capabilities (kernel policy `.required`), so the app ships without user-facing plugin toggles: the video stack cannot be disabled, and no configurable plugins exist for the plugin manager to list.

Platform playback is provided by [`MPVKit`](Packages/MPVKit) on macOS and [`HEVCDecoder`](Packages/HEVCDecoder) on iOS. Vendored FFmpeg/mpv dylibs are copied into the app bundle by [`copy-vendored-macos-dylibs.sh`](Scripts/copy-vendored-macos-dylibs.sh) during signed macOS builds.

## Requirements

- macOS 15.0 or later
- iOS 18.0 or later
- Xcode 27.2 or later. The project uses Xcode's JSON project format (`project.xcproj`).
- Swift 6.0 or later

## Build and run

### Open in Xcode

```bash
git clone https://github.com/CofficLab/ReelPod.git
cd ReelPod
open ReelPod.xcodeproj
```

Select the **ReelPod** scheme, then build and run with ⌘B / ⌘R. On first launch, choose or import a folder to build your library.

### Build from the command line

For a reproducible local Debug build using the checked-in package resolutions:

```bash
xcodebuild \
  -project ReelPod.xcodeproj \
  -scheme ReelPod \
  -configuration Debug \
  -destination 'platform=macOS' \
  -disableAutomaticPackageResolution \
  -onlyUsePackageVersionsFromResolvedFile \
  build
```

Package tests are run from their individual package directories, for example:

```bash
swift test --package-path Packages/PluginVideoRepository
swift test --package-path Packages/PluginVideoLibrary
swift test --package-path Packages/PluginVideoPlayback
```

There is no root `Package.swift`; the application is built through `ReelPod.xcodeproj`, while the reusable components are Swift packages under [`Packages/`](Packages/).

> A build with `CODE_SIGNING_ALLOWED=NO` skips the vendored-dylib copy phase. Use a normally signed Xcode build to run the app with MPV/FFmpeg playback.

## Branches and CI

The branch model matches CofficLab/Cisum: `dev` is for day-to-day development, `main` receives release merges, and an optional `pre` branch is available for betas. CI does not build or test the app; it only maintains version numbers and GitHub Releases.

- **dev** — features and fixes are merged here; pushes do not publish a release.
- **main** — a push runs **Bump**, which calculates the next version from Conventional Commits, updates `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.xcproj`, commits, pushes a `v*` tag, and then lets **Release** publish the changelog and GitHub Release.
- **pre** (optional) — a push runs **Pre Bump** to create a `p*` tag and rebase `dev` onto `pre`; **Pre Release** publishes the prerelease.

## Contributing

Issues and pull requests are welcome at [CofficLab/ReelPod](https://github.com/CofficLab/ReelPod). Branch from `dev` and target `dev` with your pull request.

## License

This project is licensed under the GNU General Public License v3.0. See [LICENSE](LICENSE) for details.
