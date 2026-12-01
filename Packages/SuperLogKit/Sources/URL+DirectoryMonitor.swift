import Combine
import Foundation

public extension URL {
    /// 监听文件夹内容变化；macOS 使用 FSEvents/DispatchSource，iOS 走轮询。
    ///
    /// 仅覆盖本地目录：ReelPod 的视频仓库始终位于 App 自己的数据根下。
    func onDirChange(
        verbose: Bool = false,
        caller: String,
        onChange: @escaping @Sendable (_ files: [URL], _ isInitialFetch: Bool, _ error: Error?) async -> Void
    ) -> AnyCancellable {
        LocalDirectoryMonitor(
            directoryURL: self,
            verbose: verbose,
            caller: caller,
            onChange: onChange
        ).start()
    }
}
