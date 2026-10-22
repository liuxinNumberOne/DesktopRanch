import AppKit

/// 牧场条几何只在这里算，PanelController 与场景不各自推算。
enum ScreenLayout {
    /// 展开时的牧场条高度；设置面板可改成小/中/大
    static var stripHeight: CGFloat = 120
    static let collapsedWidth: CGFloat = 30
    static let collapsedHeight: CGFloat = 60
    static let lampWidth: CGFloat = 24

    /// 默认放扩展屏（除主屏外的第一块），没有扩展屏时回退主屏。
    /// 不用 NSScreen.main：后者是当前焦点窗口所在屏幕，切换 App 时牧场条会乱跳。
    /// screens.first 是带菜单栏的主屏；插拔显示器由 didChangeScreenParametersNotification 触发重排。
    /// 设置面板手动选屏时优先用它；nil 走自动规则
    static var manualScreenIndex: Int? = ProcessInfo.processInfo.environment["DR_SCREEN"].flatMap(Int.init)

    static var targetScreen: NSScreen? {
        let screens = NSScreen.screens
        if let index = manualScreenIndex, screens.indices.contains(index) {
            return screens[index]
        }
        guard let mainScreen = screens.first else { return NSScreen.main }
        return screens.first { $0 !== mainScreen } ?? mainScreen
    }

    static func stripRect(on screen: NSScreen?) -> NSRect {
        guard let visible = screen?.visibleFrame else {
            return NSRect(x: 0, y: 0, width: 1440, height: stripHeight)
        }
        return NSRect(x: visible.minX, y: visible.minY, width: visible.width, height: stripHeight)
    }

    /// 收起态：屏幕上只剩路灯那么大的一块，不再挡住下层窗口（GDD D10）
    static func collapsedRect(on screen: NSScreen?) -> NSRect {
        guard let visible = screen?.visibleFrame else {
            return NSRect(x: 8, y: 0, width: collapsedWidth, height: collapsedHeight)
        }
        return NSRect(x: visible.minX + 8,
                      y: visible.minY,
                      width: collapsedWidth,
                      height: collapsedHeight)
    }

    static func rect(on screen: NSScreen?, collapsed: Bool) -> NSRect {
        collapsed ? collapsedRect(on: screen) : stripRect(on: screen)
    }
}
