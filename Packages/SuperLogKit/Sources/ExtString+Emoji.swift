import Foundation

public extension String {
    /// 根据字符串内容生成上下文相关的 emoji
    ///
    /// 这个方法会根据字符串的特征（如特定关键词）返回一个语义相关的 emoji。
    /// 如果无法匹配到合适的 emoji，则根据字符串的哈希值返回一个稳定的 emoji。
    ///
    /// - Returns: 与字符串内容相关的 emoji
    ///
    /// ## 使用示例:
    /// ```swift
    /// "UserManager".generateContextEmoji()    // 可能返回 "👤"
    /// "NetworkService".generateContextEmoji() // 可能返回 "🌐"
    /// ```
    func generateContextEmoji() -> String {
        let lowercased = self.lowercased()
        
        // 用户相关
        if lowercased.contains("user") || lowercased.contains("account") || lowercased.contains("profile") {
            return "👤"
        }
        
        // 网络相关
        if lowercased.contains("network") || lowercased.contains("http") || lowercased.contains("api") || lowercased.contains("request") {
            return "🌐"
        }
        
        // 数据库相关
        if lowercased.contains("database") || lowercased.contains("db") || lowercased.contains("store") || lowercased.contains("repository") {
            return "💾"
        }
        
        // 视图/UI 相关
        if lowercased.contains("view") || lowercased.contains("ui") || lowercased.contains("screen") {
            return "📱"
        }
        
        // 控制器/管理器
        if lowercased.contains("controller") || lowercased.contains("manager") {
            return "🎮"
        }
        
        // 服务
        if lowercased.contains("service") {
            return "⚙️"
        }
        
        // 文件相关
        if lowercased.contains("file") || lowercased.contains("document") {
            return "📄"
        }
        
        // 缓存相关
        if lowercased.contains("cache") {
            return "⚡️"
        }
        
        // 日志相关
        if lowercased.contains("log") || lowercased.contains("logger") {
            return "📝"
        }
        
        // 配置相关
        if lowercased.contains("config") || lowercased.contains("setting") {
            return "⚙️"
        }
        
        // 默认：根据哈希值返回稳定的 emoji
        let emojiArray = ["🔵", "🟢", "🟡", "🟠", "🔴", "🟣", "🔷", "🔶", "⬛", "⬜"]
        let index = abs(self.hashValue) % emojiArray.count
        return emojiArray[index]
    }
}
