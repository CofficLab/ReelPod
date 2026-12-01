# ReelPod

ReelPod 是从 [GameFactory](https://github.com/CofficLab/GameFactory) 中提取出来的独立 App 工程。
视频库与播放器沿用 Cisum 的视频插件栈：macOS 使用 FFmpeg/mpv，iOS 使用 AVPlayer 链路；
装配沿用 LumiFactory（`HostManifest` + `KernelBootstrapper`）。

## 结构

- `ReelPodApp/`：App 薄壳（`ReelPodManifest`、平台入口、宿主 Provider 接线）
- `ReelPodUITests/`：UI 测试
- `Packages/`：ReelPod 业务与播放相关 Swift 包（含 vendored FFmpeg/mpv dylib）
- `Config/`：xcconfig 共享配置
- `Scripts/`：构建期拷贝并签名 vendored dylib
- `.github/`：版本 bump 与 GitHub Release 工作流

## 构建

```bash
xcodebuild -project ReelPod.xcodeproj -scheme ReelPod -configuration Debug -destination 'platform=macOS' build
```

版本号位于 `ReelPod.xcodeproj/project.xcproj`（`MARKETING_VERSION` /
`CURRENT_PROJECT_VERSION`），由 CI 统一维护，不写在 xcconfig 中。

## CI

参考 CofficLab/Cisum 的发布流程，但不执行构建或测试：

- push 到 `main` 后，`.github/workflows/release.yml` 按 Conventional Commits 计算版本；
- 写入 `project.xcproj` 的版本号与构建号，提交并打 `v*` tag；
- 生成 changelog 并创建 GitHub Release。

首次推送到 GitHub 前需先创建远程仓库（例如 `CofficLab/ReelPod`），然后：

```bash
git init
git add .
git commit -m "chore: extract ReelPod from GameFactory"
git branch -M main
git remote add origin https://github.com/CofficLab/ReelPod.git
git push -u origin main
```

第一次 push 后 CI 会自动 bump 到下一个版本并发布 Release。

## 许可证

见 [LICENSE](LICENSE)。
