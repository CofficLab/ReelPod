# ReelPod

ReelPod 是一款面向 macOS 与 iOS 的本地视频库与播放器。它扫描你自己的文件夹，帮助你整理和重新发现视频，并通过原生播放引擎在基于 LumiFactory 的插件化应用中播放。

📖 [中文版](README_zh.md) | [English](README.md)

[![Swift](https://img.shields.io/badge/Swift-6.0+-orange.svg)](https://swift.org)
[![macOS](https://img.shields.io/badge/macOS-15.0+-blue.svg)](https://developer.apple.com/macos/)
[![iOS](https://img.shields.io/badge/iOS-18.0+-lightgrey.svg)](https://developer.apple.com/ios/)
[![License](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![Latest release](https://img.shields.io/github/v/release/CofficLab/ReelPod?label=release&color=blue)](https://github.com/CofficLab/ReelPod/releases)

## 功能特性

- **基于文件夹的视频库** — 将 ReelPod 指向本地文件夹，在文件旁维护视频元数据、标签、评分和播放进度。
- **按场景切换的视频界面** — 进入视频场景时由视频库接管主窗口，离开后恢复共享应用外壳。
- **整理工具** — 搜索、作用域、文件夹、标签、收藏、排序、网格/列表布局、检查器，以及继续观看队列。
- **覆盖式播放器** — 可调整大小的播放器覆盖层，支持续播位置、队列切换、播放速度和迷你播放器。
- **原生播放引擎** — macOS 通过 MPVKit 使用 FFmpeg/mpv，iOS 使用 AVPlayer 与硬件 HEVC 播放链路。
- **共享 LumiFactory 外壳** — 工具栏、设置、插件生命周期、关于页面和主题基础设施均来自共享宿主，而不是应用内复制一份。

## 下载

从 [Releases](https://github.com/CofficLab/ReelPod/releases) 页面下载最新版本。

## 架构设计

```mermaid
graph TB
    APP[ReelPodApp<br/>应用入口]
    FL[LumiFactory<br/>宿主清单 + 内核启动]
    K[KernelCore<br/>Provider 注册表 + 插件生命周期]
    PF[Provider* 包<br/>共享能力契约]
    PL[Plugin* 包<br/>视频功能]
    UI[WorkbenchRootView + LumiUI<br/>共享外壳与设计系统]

    APP --> FL
    FL --> K
    FL --> PF
    FL --> PL
    K --> PF
    K --> PL
    FL --> UI
    PL --> UI
```

- **ReelPodApp**：应用入口。[`ReelPodManifest`](ReelPodApp/ReelPodManifest.swift) 声明宿主身份、插件、存储和场景接线；[`ReelPodHostProviders`](ReelPodApp/ReelPodHostProviders.swift) 注册 App 域 Provider。
- **LumiFactory**：装配共享根视图、设置窗口、插件生命周期和平台场景。
- **KernelCore**：提供类型安全的 Provider 注册/解析和插件生命周期管理。
- **Provider 包**：定义视频仓库、播放、场景、插件和存储等能力契约。
- **Plugin 包**：实现视频库、仓库扫描和播放引擎。
- **WorkbenchRootView 与 LumiUI**：提供共享工具栏、内容区和设计系统。

### 视频技术栈

视频功能与 Cisum 共享，并拆分为三个插件：

- [`PluginVideoRepository`](Packages/PluginVideoRepository)：扫描文件夹、持久化元数据，并暴露 `VideoRepositoryProviding`。
- [`PluginVideoLibrary`](Packages/PluginVideoLibrary)：按场景贡献视频库页面和 macOS 播放器覆盖层。
- [`PluginVideoPlayback`](Packages/PluginVideoPlayback)：选择播放引擎，并暴露 `VideoPlaybackProviding`。

三者都是宿主必需能力（内核策略 `.required`），因此应用不提供面向用户的插件启停：视频技术栈不可被禁用，插件管理器也没有可配置插件可列出。

平台播放分别由 macOS 上的 [`MPVKit`](Packages/MPVKit) 和 iOS 上的 [`HEVCDecoder`](Packages/HEVCDecoder) 提供。macOS 签名构建会通过 [`copy-vendored-macos-dylibs.sh`](Scripts/copy-vendored-macos-dylibs.sh) 将 vendored FFmpeg/mpv dylib 拷贝进 App 包。

## 系统要求

- macOS 15.0 或更高版本
- iOS 18.0 或更高版本
- Xcode 27.2 或更高版本。工程使用 Xcode 的 JSON 工程格式（`project.xcproj`）。
- Swift 6.0 或更高版本

## 构建与运行

### 在 Xcode 中打开

```bash
git clone https://github.com/CofficLab/ReelPod.git
cd ReelPod
open ReelPod.xcodeproj
```

选择 **ReelPod** scheme，使用 ⌘B 构建、⌘R 运行。首次启动后，选择或导入一个文件夹来建立视频库。

### 使用命令行构建

使用仓库中锁定的 Package 版本进行可复现的 Debug 构建：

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

Package 测试需要在各自的包目录中运行，例如：

```bash
swift test --package-path Packages/PluginVideoRepository
swift test --package-path Packages/PluginVideoLibrary
swift test --package-path Packages/PluginVideoPlayback
```

仓库根目录没有 `Package.swift`；应用通过 `ReelPod.xcodeproj` 构建，可复用组件则位于 [`Packages/`](Packages/) 下的 Swift Package 中。

> 使用 `CODE_SIGNING_ALLOWED=NO` 构建会跳过 vendored dylib 拷贝步骤。若要运行带 MPV/FFmpeg 播放的 App，请使用正常签名的 Xcode 构建。

## 分支与 CI

分支模型与 CofficLab/Cisum 一致：`dev` 用于日常开发，`main` 接收发布合并，可选的 `pre` 分支用于 beta 预发布。CI 不构建或测试 App，只维护版本号和 GitHub Release。

- **dev**：功能与修复合并到此；push 不发布 Release。
- **main**：push 后运行 **Bump**，按 Conventional Commits 计算下一个版本，更新 `project.xcproj` 中的 `MARKETING_VERSION` 与 `CURRENT_PROJECT_VERSION`，提交并推送 `v*` tag；随后由 **Release** 发布 changelog 和 GitHub Release。
- **pre**（可选）：push 后运行 **Pre Bump** 生成 `p*` tag 并把 `dev` rebase 到 `pre`；**Pre Release** 发布预发布版本。

## 参与贡献

欢迎在 [CofficLab/ReelPod](https://github.com/CofficLab/ReelPod) 提交 Issue 与 Pull Request。请从 `dev` 拉出分支，并向 `dev` 发起 Pull Request。

## 许可证

本项目采用 GNU 通用公共许可证 v3.0，详情请查看 [LICENSE](LICENSE)。
