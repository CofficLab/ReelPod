import Foundation

/// ReelPod 的对外法律链接。
///
/// 装配层（Factory\*）只负责把这组链接交给共享的「关于」插件，
/// 链接本身集中在这里，避免各平台各写一份而漂移。
public enum ReelPodLegalLinks {
    /// 官方网站（产品页）。
    public static let website = URL(string: "https://coffic.cn/reelpod")!

    /// 隐私政策。
    public static let privacyPolicy = URL(string: "https://coffic.cn/privacy")!

    /// 服务条款。
    public static let termsOfService = URL(string: "https://coffic.cn/terms")!
}
