import Foundation
import KernelCore
import ProviderPlayback
import ProviderReelPod
import ReelPodDomain
import Testing

@testable import PluginPlayback

/// 播放插件：播放前校验、队列导航、播放控制与插件生命周期。
@Suite("PluginPlayback / 播放插件", .serialized)
@MainActor
struct PlaybackPluginTests {
    // MARK: - 引擎与初始状态

    @Test("播放引擎有两种且取值稳定")
    func playbackEnginesAreStable() {
        #expect(PlaybackEngine.avPlayer.rawValue == "avPlayer")
        #expect(PlaybackEngine.hevcDecoder.rawValue == "hevcDecoder")
        #expect(PlaybackEngine.avPlayer != PlaybackEngine.hevcDecoder)
    }

    @Test("初始状态为空闲且没有当前视频")
    func initialStateIsIdle() {
        let plugin = PlaybackPluginImpl()

        #expect(plugin.playerState == .idle)
        #expect(plugin.currentItem == nil)
        #expect(plugin.currentItemURL == nil)
        #expect(plugin.playerError == nil)
        #expect(plugin.isPlaying == false)
        #expect(plugin.currentTime == 0)
        #expect(plugin.duration == 0)
        #expect(plugin.downloadProgress == 0)
        #expect(plugin.didFinishPlayback == false)
        #expect(plugin.engine == .avPlayer)
        #expect(plugin.contributions.isEmpty)
    }

    // MARK: - 播放前校验

    @Test("文件不存在时播放失败")
    func playingMissingFileFails() {
        let plugin = PlaybackPluginImpl()
        let missing = FileManager.default.temporaryDirectory
            .appendingPathComponent("missing-\(UUID().uuidString).mp4")

        plugin.play(url: missing)

        #expect(plugin.playerState == .failed(message: "File does not exist"))
        #expect(plugin.playerError == "File does not exist")
        #expect(plugin.isPlaying == false)
    }

    @Test("传入目录时播放失败")
    func playingDirectoryFails() {
        let plugin = PlaybackPluginImpl()
        let directory = makeTempDirectory()

        plugin.play(url: directory)

        #expect(plugin.playerState == .failed(message: "Path is a directory, not a file"))
        #expect(plugin.playerError == "Path is a directory, not a file")
    }

    @Test("空文件时播放失败")
    func playingEmptyFileFails() {
        let plugin = PlaybackPluginImpl()
        let empty = makeTempFile(named: "empty.mp4", contents: "")

        plugin.play(url: empty)

        #expect(plugin.playerState == .failed(message: "File has zero bytes"))
        #expect(plugin.playerError == "File has zero bytes")
    }

    @Test("扩展名不受支持时播放失败")
    func playingUnsupportedFormatFails() {
        let plugin = PlaybackPluginImpl()
        let text = makeTempFile(named: "notes.txt", contents: "not a video")

        plugin.play(url: text)

        #expect(plugin.playerState == .failed(message: "Unsupported video format: txt"))
        #expect(plugin.playerError == "Unsupported video format: txt")
    }

    @Test("没有扩展名时播放失败")
    func playingFileWithoutExtensionFails() {
        let plugin = PlaybackPluginImpl()
        let noExtension = makeTempFile(named: "video", contents: "not a video")

        plugin.play(url: noExtension)

        #expect(plugin.playerState == .failed(message: "Unsupported video format: (none)"))
        #expect(plugin.playerError == "Unsupported video format: (none)")
    }

    @Test("支持的视频文件会进入播放状态")
    func playingSupportedFileStartsPlayback() {
        let plugin = PlaybackPluginImpl()
        let video = makeTempFile(named: "clip.mp4", contents: "fake mp4 payload")

        plugin.play(url: video)

        #expect(plugin.currentItemURL == video)
        #expect(plugin.currentItem?.title == "clip.mp4")
        #expect(plugin.currentItem?.progress == VideoPlaybackProgress.empty)
        #expect(plugin.isPlaying == true)
        #expect(plugin.didFinishPlayback == false)
        #expect(plugin.playerError == nil)
    }

    // MARK: - 队列播放

    @Test("空队列不会改变播放状态")
    func playingEmptyQueueDoesNothing() {
        let plugin = PlaybackPluginImpl()

        plugin.playQueue(urls: [], title: "空的", startingAt: 0)

        #expect(plugin.playerState == .idle)
        #expect(plugin.currentItem == nil)
        #expect(plugin.currentItemURL == nil)
        #expect(plugin.isPlaying == false)
    }

    @Test("队列会从指定下标开始播放")
    func queueStartsAtGivenIndex() {
        let plugin = PlaybackPluginImpl()
        let videos = makeTempFiles(named: ["a.mp4", "b.mp4", "c.mp4"])

        plugin.playQueue(urls: videos, title: "列表", startingAt: 1)

        #expect(plugin.currentItemURL == videos[1])
        #expect(plugin.currentItem?.title == "b.mp4")
        #expect(plugin.isPlaying == true)
    }

    @Test("队列下标越界时会被夹到有效范围内")
    func queueIndexIsClamped() {
        let plugin = PlaybackPluginImpl()
        let videos = makeTempFiles(named: ["a.mp4", "b.mp4", "c.mp4"])

        plugin.playQueue(urls: videos, title: "列表", startingAt: 99)
        #expect(plugin.currentItemURL == videos[2])

        plugin.playQueue(urls: videos, title: "列表", startingAt: -5)
        #expect(plugin.currentItemURL == videos[0])
    }

    @Test("可以在队列中前进")
    func selectNextAdvancesInQueue() {
        let plugin = PlaybackPluginImpl()
        let videos = makeTempFiles(named: ["a.mp4", "b.mp4", "c.mp4"])
        plugin.playQueue(urls: videos, title: "列表", startingAt: 0)

        #expect(plugin.selectNext() == true)
        #expect(plugin.currentItemURL == videos[1])
        #expect(plugin.currentItem?.title == "b.mp4")
        #expect(plugin.isPlaying == true)
        #expect(plugin.didFinishPlayback == false)
    }

    @Test("队列末尾没有下一个时返回 false")
    func selectNextAtQueueEndReturnsFalse() {
        let plugin = PlaybackPluginImpl()
        let videos = makeTempFiles(named: ["a.mp4", "b.mp4"])
        plugin.playQueue(urls: videos, title: "列表", startingAt: 1)

        #expect(plugin.selectNext() == false)
        #expect(plugin.currentItemURL == videos[1])
    }

    @Test("没有队列时无法前进")
    func selectNextWithoutQueueReturnsFalse() {
        let plugin = PlaybackPluginImpl()

        #expect(plugin.selectNext() == false)
    }

    @Test("可以在队列中后退")
    func selectPreviousGoesBackInQueue() {
        let plugin = PlaybackPluginImpl()
        let videos = makeTempFiles(named: ["a.mp4", "b.mp4", "c.mp4"])
        plugin.playQueue(urls: videos, title: "列表", startingAt: 2)

        plugin.selectPrevious()

        #expect(plugin.currentItemURL == videos[1])
        #expect(plugin.currentItem?.title == "b.mp4")
        #expect(plugin.isPlaying == true)
    }

    @Test("队列第一个没有上一个时保持不变")
    func selectPreviousAtQueueStartKeepsCurrent() {
        let plugin = PlaybackPluginImpl()
        let videos = makeTempFiles(named: ["a.mp4", "b.mp4"])
        plugin.playQueue(urls: videos, title: "列表", startingAt: 0)

        plugin.selectPrevious()

        #expect(plugin.currentItemURL == videos[0])
    }

    @Test("没有队列时后退不会改变当前视频")
    func selectPreviousWithoutQueueKeepsCurrent() {
        let plugin = PlaybackPluginImpl()

        plugin.selectPrevious()

        #expect(plugin.currentItem == nil)
        #expect(plugin.currentItemURL == nil)
    }

    // MARK: - 播放控制

    @Test("停止会清空播放状态")
    func stopResetsEverything() {
        let plugin = PlaybackPluginImpl()
        let videos = makeTempFiles(named: ["a.mp4", "b.mp4"])
        plugin.playQueue(urls: videos, title: "列表", startingAt: 0)
        plugin.seek(to: 30)

        plugin.stop()

        #expect(plugin.playerState == .idle)
        #expect(plugin.currentItem == nil)
        #expect(plugin.currentItemURL == nil)
        #expect(plugin.playerError == nil)
        #expect(plugin.isPlaying == false)
        #expect(plugin.currentTime == 0)
        #expect(plugin.duration == 0)
        #expect(plugin.downloadProgress == 0)
        #expect(plugin.didFinishPlayback == false)
    }

    @Test("暂停与恢复会切换播放状态")
    func pauseAndResumeToggleState() {
        let plugin = PlaybackPluginImpl()

        plugin.pause()
        #expect(plugin.playerState == .paused)
        #expect(plugin.isPlaying == false)

        plugin.resume()
        #expect(plugin.playerState == .playing)
        #expect(plugin.isPlaying == true)
    }

    @Test("跳转会更新当前播放位置")
    func seekUpdatesCurrentTime() {
        let plugin = PlaybackPluginImpl()

        plugin.seek(to: 12.5)

        #expect(plugin.currentTime == 12.5)
    }

    @Test("进度记录只在内存中，不改动当前条目")
    func saveProgressDoesNotMutateCurrentItem() {
        let plugin = PlaybackPluginImpl()
        let videos = makeTempFiles(named: ["a.mp4"])
        plugin.playQueue(urls: videos, title: "列表", startingAt: 0)
        let item = plugin.currentItem
        #expect(item != nil)

        if let item {
            let progress = VideoPlaybackProgress(
                position: 42,
                duration: 100,
                playCount: 3,
                lastPlayedAt: Date(),
                completedAt: nil
            )
            plugin.saveProgress(progress, for: item)
        }

        // 进度由 ReelPodViewModel 观察后写入 SwiftData，插件自身不保存。
        #expect(plugin.currentItem?.progress == VideoPlaybackProgress.empty)
    }

    // MARK: - 播放倍速与边界语义

    @Test("播放倍速默认 1.0 且可写")
    func playbackRateIsWritable() {
        let plugin = PlaybackPluginImpl()

        #expect(plugin.playbackRate == .normal)
        #expect(plugin.playbackRate.value == 1.0)

        plugin.playbackRate = .double

        #expect(plugin.playbackRate == .double)
        #expect(plugin.playbackRate.value == 2.0)
    }

    @Test("跳转到负数时属性保留原值")
    func seekToNegativeTimeKeepsRawValue() {
        let plugin = PlaybackPluginImpl()

        plugin.seek(to: -3)

        // 实现只用 max(0, time) 夹取了传给 AVPlayer 的 CMTime，
        // currentTime 属性仍然写入调用方传入的原始值。
        #expect(plugin.currentTime == -3)
    }

    @Test("单文件播放会清空已有队列")
    func playSingleFileClearsQueue() {
        let plugin = PlaybackPluginImpl()
        let videos = makeTempFiles(named: ["a.mp4", "b.mp4"])
        plugin.playQueue(urls: videos, title: "列表", startingAt: 0)

        let single = makeTempFile(named: "solo.mp4", contents: "fake mp4 payload")
        plugin.play(url: single)

        #expect(plugin.currentItemURL == single)
        #expect(plugin.selectNext() == false)
    }

    @Test("播放失败时仍会记录当前条目")
    func failedPlayStillRecordsCurrentItem() {
        let plugin = PlaybackPluginImpl()
        let missing = FileManager.default.temporaryDirectory
            .appendingPathComponent("missing-\(UUID().uuidString).mp4")

        plugin.play(url: missing)

        // 实现在校验文件之前就写入 currentItem / currentItemURL。
        #expect(plugin.currentItemURL == missing)
        #expect(plugin.currentItem?.title == missing.lastPathComponent)
        #expect(plugin.playerState == .failed(message: "File does not exist"))
    }

    @Test("停止不会重置播放倍速")
    func stopKeepsPlaybackRate() {
        let plugin = PlaybackPluginImpl()
        plugin.playbackRate = .oneAndHalf

        plugin.stop()

        #expect(plugin.playbackRate == .oneAndHalf)
    }

    // MARK: - 插件生命周期

    @Test("启动后注册播放能力并贡献播放视图")
    func bootRegistersProviderAndContribution() throws {
        let kernel = KernelCoreContainer()
        let plugin = PlaybackPluginImpl()

        try kernel.start(plugins: [plugin])

        #expect(kernel.resolveProvider((any PlaybackProviding).self) != nil)
        #expect(plugin.contributions.count == 1)
        #expect(plugin.contributions.first?.id == "playback")
        #expect(plugin.contributions.first?.title == "Playback")
        #expect(kernel.isPluginRegistered(id: "playback"))
    }

    @Test("停止后撤回播放视图贡献")
    func shutdownRemovesContribution() throws {
        let kernel = KernelCoreContainer()
        let plugin = PlaybackPluginImpl()

        try kernel.start(plugins: [plugin])
        #expect(plugin.contributions.count == 1)

        try kernel.stop()

        #expect(plugin.contributions.isEmpty)
    }

    // MARK: - 辅助

    /// 在临时目录里造一个真实存在的文件。
    private func makeTempFile(named name: String, contents: String) -> URL {
        let directory = makeTempDirectory()
        let url = directory.appendingPathComponent(name)
        _ = FileManager.default.createFile(atPath: url.path, contents: Data(contents.utf8))
        return url
    }

    /// 造若干个真实存在的视频文件。
    private func makeTempFiles(named names: [String]) -> [URL] {
        let directory = makeTempDirectory()
        return names.map { name in
            let url = directory.appendingPathComponent(name)
            _ = FileManager.default.createFile(
                atPath: url.path,
                contents: Data("fake video payload".utf8)
            )
            return url
        }
    }

    /// 造一个空目录。
    private func makeTempDirectory() -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("plugin-playback-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        return directory
    }
}
