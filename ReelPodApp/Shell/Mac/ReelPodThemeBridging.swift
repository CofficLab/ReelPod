import LumiThemePack
#if os(macOS)
import KernelCore
import LumiUI
import ProviderTheme
import SwiftUI

/// ReelPod 主题桥接：把 `ThemeProviding` 选中的主题（ProviderTheme.LumiTheme）
/// 桥接到 LumiUI 渲染体系，与 BookletMaker 的 `DefaultViewFactory` 保持一致。
///
/// - `syncLumiTheme`：将选中主题的语义色板写入 `ActiveChromeTheme` 与
///   `LumiUIThemeStore`，让 LumiUI 组件（设置窗口、主窗口 chrome）按主题渲染。
/// - `themed`：用 `ReelPodThemeHostingView` 包装视图，主题切换时实时刷新，
///   并跟随主题的明暗外观与背景色。
@MainActor
enum ReelPodThemeBridging {
    /// 把 `ThemeProviding` 选中的主题桥接到 LumiUI 主题体系。
    static func syncLumiTheme(_ provider: any ThemeProviding) {
        guard let selected = provider.selectedTheme else { return }
        let colorScheme: ColorScheme
        switch selected.appearanceKind {
        case .dark:
            colorScheme = .dark
        case .light:
            colorScheme = .light
        case .system:
            colorScheme = SystemAppearanceResolver.effectiveColorScheme
        }

        ResolvedSystemColorScheme.current = colorScheme

        let chrome = LumiPaletteChromeTheme(theme: selected, colorScheme: colorScheme)
        ActiveChromeTheme.current = chrome
        LumiUIThemeStore.shared.setTheme(ChromeToUIThemeAdapter(chrome: chrome))
    }

    /// 主题感知的视图包装：未注册 ThemeProviding 时原样返回。
    static func themed(_ view: AnyView, kernel: KernelCoreContainer) -> AnyView {
        guard let theme = kernel.resolveProvider((any ThemeProviding).self) else {
            return view
        }
        return AnyView(ReelPodThemeHostingView(theme: theme, content: view))
    }
}

/// 主题感知的视图包装：监听主题切换，刷新 LumiUI 桥接并跟随明暗外观。
@MainActor
private struct ReelPodThemeHostingView<Content: View>: View {
    let theme: any ThemeProviding
    let content: Content

    @StateObject private var themeObservation: ReelPodThemeObservationModel
    @State private var refreshTick = false

    init(theme: any ThemeProviding, content: Content) {
        self.theme = theme
        self.content = content
        _themeObservation = StateObject(wrappedValue: ReelPodThemeObservationModel(theme: theme))
    }

    var body: some View {
        content
            .preferredColorScheme(preferredColorScheme)
            .background(backgroundColor)
            .onAppear { ReelPodThemeBridging.syncLumiTheme(theme) }
            .onReceive(themeObservation.$revision) { _ in
                refreshTick.toggle()
                ReelPodThemeBridging.syncLumiTheme(theme)
            }
    }

    private var preferredColorScheme: ColorScheme? {
        switch theme.selectedTheme?.appearanceKind ?? .system {
        case .dark: return .dark
        case .light: return .light
        case .system: return ResolvedSystemColorScheme.current
        }
    }

    private var backgroundColor: Color {
        guard let selected = theme.selectedTheme else {
            return Color(nsColor: .windowBackgroundColor)
        }

        let colorScheme: ColorScheme
        switch selected.appearanceKind {
        case .dark:
            colorScheme = .dark
        case .light:
            colorScheme = .light
        case .system:
            colorScheme = ResolvedSystemColorScheme.current
        }
        return selected.palette.backgroundMedium.color(colorScheme: colorScheme)
    }
}

@MainActor
private final class ReelPodThemeObservationModel: ObservableObject {
    @Published private(set) var revision = 0
    private var handle: (any ThemeProvidingObserverHandle)?

    init(theme: any ThemeProviding) {
        handle = theme.addObserver { [weak self] _ in
            self?.revision += 1
        }
    }
}
#endif
