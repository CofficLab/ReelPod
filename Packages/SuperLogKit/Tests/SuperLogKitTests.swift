import Foundation
import Testing

import ReelPodSuperLogKit

/// SuperLogKit：上下文 emoji、QoS 描述与统一日志前缀
@Suite("ReelPodSuperLogKit / 统一日志工具", .serialized)
struct SuperLogKitTests {
    // MARK: - 上下文 emoji

    @Test("按关键词生成语义化 emoji")
    func contextEmojiFollowsKeywords() {
        #expect("UserManager".generateContextEmoji() == "👤")
        #expect("AccountService".generateContextEmoji() == "👤")
        #expect("NetworkClient".generateContextEmoji() == "🌐")
        #expect("HttpRequest".generateContextEmoji() == "🌐")
        #expect("DatabaseStore".generateContextEmoji() == "💾")
        #expect("HomeView".generateContextEmoji() == "📱")
        #expect("MainController".generateContextEmoji() == "🎮")
        #expect("PaymentService".generateContextEmoji() == "⚙️")
        #expect("FileReader".generateContextEmoji() == "📄")
        #expect("CacheBox".generateContextEmoji() == "⚡️")
        #expect("AppLogger".generateContextEmoji() == "📝")
        #expect("ConfigLoader".generateContextEmoji() == "⚙️")
    }

    @Test("关键词匹配忽略大小写")
    func contextEmojiIsCaseInsensitive() {
        #expect("userManager".generateContextEmoji() == "👤")
        #expect("USERMANAGER".generateContextEmoji() == "👤")
    }

    @Test("无匹配关键词时回退到稳定的基础色块")
    func contextEmojiFallsBackToStableColor() {
        let emoji = "zzz".generateContextEmoji()
        let fallback = ["🔵", "🟢", "🟡", "🟠", "🔴", "🟣", "🔷", "🔶", "⬛", "⬜"]

        #expect(fallback.contains(emoji))
        #expect("zzz".generateContextEmoji() == emoji)
    }

    // MARK: - QoS 描述

    @Test("各 QoS 档位都有固定文案")
    func qualityOfServiceDescriptionsAreStable() {
        #expect(QualityOfService.userInteractive.description() == "🔥 UserInteractive")
        #expect(QualityOfService.userInitiated.description() == "2️⃣ UserInitiated")
        #expect(QualityOfService.default.description() == "3️⃣ Default")
        #expect(QualityOfService.utility.description() == "4️⃣ Utility")
        #expect(QualityOfService.background.description() == "5️⃣ Background")
    }

    @Test("关闭名称后只返回 emoji")
    func qualityOfServiceDescriptionCanOmitName() {
        #expect(QualityOfService.userInteractive.description(withName: false) == "🔥")
        #expect(QualityOfService.userInitiated.description(withName: false) == "2️⃣")
        #expect(QualityOfService.default.description(withName: false) == "3️⃣")
        #expect(QualityOfService.utility.description(withName: false) == "4️⃣")
        #expect(QualityOfService.background.description(withName: false) == "5️⃣")
    }

    @Test("主线程返回 userInteractive 的 QoS 描述")
    func mainThreadQosDescription() async {
        // Swift Testing 的用例默认跑在非主线程，需要显式回到主线程断言。
        let description = await MainActor.run { Thread.currentQosDescription }

        #expect(description == "🔥")
    }

    @Test("任意线程的 QoS 描述都落在已知集合内")
    func threadQosDescriptionIsKnown() async {
        let known = ["🔥", "2️⃣", "3️⃣", "4️⃣", "5️⃣"]

        let current = Thread.currentQosDescription
        #expect(known.contains(current))

        let background = await Task.detached(priority: .background) {
            Thread.currentQosDescription
        }.value
        #expect(known.contains(background))
    }

    // MARK: - SuperLog 协议

    @Test("日志前缀包含线程标识、emoji 与补齐后的作者名")
    func logPrefixFormat() {
        let prefix = DemoLogger.t

        #expect(prefix.hasPrefix(Thread.currentQosDescription + " | "))
        #expect(prefix.hasSuffix(" | "))
        #expect(prefix.contains("🚀"))
        // 作者名按 27 宽度右侧补空格。
        #expect(prefix.contains("DemoLogger" + String(repeating: " ", count: 18)))
    }

    @Test("实例层的作者名与类名一致")
    func instanceAuthorMatchesClassName() {
        let logger = DemoLogger()

        #expect(logger.author == "DemoLogger")
        #expect(logger.className == "DemoLogger")
        #expect(logger.isMain == Thread.isMainThread)
        #expect(logger.t == DemoLogger.t)
    }

    @Test("原因字符串带固定前缀")
    func reasonStringHasPrefix() {
        let logger = DemoLogger()

        #expect(logger.r("因为") == " ➡️ 因为")
        #expect(logger.makeReason("因为") == " ➡️ 因为")
    }

    @Test("onAppear / onInit 便捷文案带日志前缀")
    func lifecycleHelpersCarryPrefix() {
        #expect(DemoLogger.onAppear.hasPrefix(DemoLogger.t))
        #expect(DemoLogger.onAppear.contains("📺 OnAppear"))
        #expect(DemoLogger.onInit.hasPrefix(DemoLogger.t))
        #expect(DemoLogger.onInit.contains("🚩 Init"))
        #expect(DemoLogger.a == DemoLogger.onAppear)
        #expect(DemoLogger.i == DemoLogger.onInit)
    }

    @Test("未显式提供 emoji 时按作者名推导")
    func defaultEmojiFallsBackToAuthorName() {
        #expect(DerivedLogger.emoji == "DerivedLogger".generateContextEmoji())
    }

    @Test("作者名会去掉泛型参数")
    func authorStripsGenericArguments() {
        #expect(GenericLogger<DemoLogger>.author == "GenericLogger")
    }

    @Test("未显式提供作者名时按类型名推导")
    func defaultAuthorFallsBackToTypeName() {
        #expect(PlainLogger.author == "PlainLogger")
        #expect(PlainLogger().author == "PlainLogger")
        #expect(PlainLogger().className == "PlainLogger")
    }

    @Test("实例层的 a / i 与静态版本一致")
    func instanceShortcutsMatchStaticOnes() {
        let logger = DemoLogger()

        #expect(logger.a == DemoLogger.a)
        #expect(logger.i == DemoLogger.i)
        #expect(logger.a == DemoLogger.onAppear)
        #expect(logger.i == DemoLogger.onInit)
    }
}

/// 显式提供 emoji 的日志类型。
private struct DemoLogger: SuperLog {
    nonisolated static let emoji = "🚀"
    nonisolated static let author = "DemoLogger"
}

/// 未提供 emoji 的日志类型，emoji 由作者名推导。
private struct DerivedLogger: SuperLog {
    nonisolated static let author = "DerivedLogger"
}

/// 未提供任何自定义成员的日志类型，author 与 emoji 都走默认实现。
private struct PlainLogger: SuperLog {}

/// 带泛型参数的日志类型。
private struct GenericLogger<T>: SuperLog {
    nonisolated static var author: String { "GenericLogger" }
}
