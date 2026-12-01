import Foundation

/// 为QualityOfService提供友好的描述字符串
///
/// 这个扩展为系统的QualityOfService枚举提供了易于阅读的描述，
/// 包括emoji图标和可选的名称显示，便于调试和日志输出。
///
/// ## 使用示例:
/// ```swift
/// let qos = Thread.current.qualityOfService
/// print(qos.description()) // 输出如 "🔥 UserInteractive"
/// print(qos.description(withName: false)) // 仅输出emoji: "🔥"
/// ```
extension QualityOfService {
    /// 获取当前QoS级别的友好描述
    ///
    /// - Parameter withName: 是否在返回的描述中包含QoS级别的名称，默认为true
    /// - Returns: 包含emoji和可选名称的描述字符串
    public func description(withName: Bool = true) -> String {
        switch self {
        case .userInteractive: return withName ? "🔥 UserInteractive" : "🔥"
        case .userInitiated: return withName ? "2️⃣ UserInitiated" : "2️⃣"
        case .default: return withName ? "3️⃣ Default" : "3️⃣"
        case .utility: return withName ? "4️⃣ Utility" : "4️⃣"
        case .background: return withName ? "5️⃣ Background" : "5️⃣"
        default: return withName ? "6️⃣ Unknown" : "6️⃣"
        }
    }
}

/// Thread 类型的扩展，提供线程服务质量相关的功能
public extension Thread {
    /// 获取当前线程的服务质量(QoS)描述字符串
    ///
    /// 返回当前线程的服务质量级别的描述，不包含名称部分，只返回对应的标识符
    ///
    /// ## 返回值示例:
    /// - 主线程: "[UI]"
    /// - 用户交互线程: "[UI]"
    /// - 用户发起线程: "[IN]"
    /// - 默认线程: "[DF]"
    /// - 实用工具线程: "[UT]"
    /// - 后台线程: "[BG]"
    /// - 未指定: "[UN]"
    ///
    /// ## 使用示例:
    /// ```swift
    /// // 在任意线程中获取当前线程的QoS描述
    /// let qosDesc = Thread.currentQosDescription
    /// print("当前线程: \(qosDesc)") // 例如输出: "当前线程: [BG]"
    /// ```
    static var currentQosDescription: String {
        if Thread.isMainThread {
            return QualityOfService.userInteractive.description(withName: false)
        }
        // Use pthread API to safely get QoS without relying on Thread.current,
        // which may trap on Swift Concurrency cooperative pool threads.
        var qosClass: qos_class_t = QOS_CLASS_UNSPECIFIED
        var relativePriority: Int32 = 0
        pthread_get_qos_class_np(pthread_self(), &qosClass, &relativePriority)
        switch qosClass {
        case QOS_CLASS_USER_INTERACTIVE: return QualityOfService.userInteractive.description(withName: false)
        case QOS_CLASS_USER_INITIATED: return QualityOfService.userInitiated.description(withName: false)
        case QOS_CLASS_DEFAULT: return QualityOfService.default.description(withName: false)
        case QOS_CLASS_UTILITY: return QualityOfService.utility.description(withName: false)
        case QOS_CLASS_BACKGROUND: return QualityOfService.background.description(withName: false)
        default: return QualityOfService.default.description(withName: false)
        }
    }
}
