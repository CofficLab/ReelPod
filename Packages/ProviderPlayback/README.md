# ProviderPlayback

播放 Provider 能力贡献包：定义能力契约与视图贡献点，供对应插件实现并注入。

## 包信息

| 项 | 值 |
| --- | --- |
| Swift 工具链 | 6.0 |
| 支持平台 | macOS 15+、iOS 18+ |
| 产品 | `ProviderPlayback` |

## 目标

| 目标 | 类型 | 依赖包 |
| --- | --- | --- |
| `ProviderPlayback` | target | ReelPodDomain |
| `ProviderPlaybackTests` | testTarget | ProviderPlayback |

## 依赖

| 包 | 来源 |
| --- | --- |
| ReelPodDomain | 本地路径 `../ReelPodDomain` |

## 目录结构

```
Sources/ProviderPlayback/
├── PlaybackProviding.swift
```

