import AppKit

/// 牧场条几何只在这里算，PanelController 与场景不各自推算。
enum ScreenLayout {
    enum HorizontalAlignment: Int, CaseIterable {
        case left
        case center
        case right
    }

    /// 展开时的牧场条高度；设置面板可改成小/中/大
    static var stripHeight: CGFloat = 120
    /// 牧场条宽度占屏幕可见宽度的百分比；设置面板可改成 50/75/100
    static var stripWidthPercent: CGFloat = 100
    /// 牧场条在屏幕内的水平位置；设置面板可改成左/中/右
    static var horizontalAlignment: HorizontalAlignment = .center
    static let collapsedWidth: CGFloat = 30
    /// 收起窗口要装下整盏路灯（高 0.45×牧场高，150 档下最高 67.5pt，含光晕余量），不能裁顶
    static let collapsedHeight: CGFloat = 80

    /// 默认放扩展屏（除主屏外的第一块），没有扩展屏时回退主屏。
    /// 不用 NSScreen.main：后者是当前焦点窗口所在屏幕，切换 App 时牧场条会乱跳。
    /// screens.first 是带菜单栏的主屏；插拔显示器由 didChangeScreenParametersNotification 触发重排。
    /// 设置面板手动选屏时优先用它；nil 走自动规则
    static var manualScreenIndex: Int?

    static var targetScreen: NSScreen? {
        let screens = NSScreen.screens
        if let index = manualScreenIndex, screens.indices.contains(index) {
            return screens[index]
        }
        guard let mainScreen = screens.first else { return NSScreen.main }
        return screens.first { $0 !== mainScreen } ?? mainScreen
    }

    static func stripRect(on screen: NSScreen?) -> NSRect {
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 0)
        let percent = min(max(stripWidthPercent, 10), 100)
        let width = (visible.width * percent / 100).rounded()
        let x: CGFloat
        switch horizontalAlignment {
        case .left:
            x = visible.minX
        case .center:
            x = visible.minX + (visible.width - width) / 2
        case .right:
            x = visible.maxX - width
        }
        return NSRect(x: x.rounded(), y: visible.minY, width: width, height: stripHeight)
    }

    /// 收起态：屏幕上只剩路灯那么大的一块，不再挡住下层窗口（GDD D10）。
    /// 路灯跟着牧场条左边缘，牧场缩窄/右移时不会跳回屏幕最左侧。
    static func collapsedRect(on screen: NSScreen?) -> NSRect {
        let strip = stripRect(on: screen)
        return NSRect(x: strip.minX + 8,
                      y: strip.minY,
                      width: collapsedWidth,
                      height: collapsedHeight)
    }

    static func rect(on screen: NSScreen?, collapsed: Bool) -> NSRect {
        collapsed ? collapsedRect(on: screen) : stripRect(on: screen)
    }
}
