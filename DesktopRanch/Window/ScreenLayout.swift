import AppKit

/// 牧场条几何只在这里算，PanelController 与场景不各自推算。
enum ScreenLayout {
    static let stripHeight: CGFloat = 120

    /// 用 screens.first（带菜单栏的主屏）而不是 NSScreen.main：
    /// 后者是当前焦点窗口所在屏幕，外接显示器时牧场条会乱跳。
    static var targetScreen: NSScreen? {
        NSScreen.screens.first ?? NSScreen.main
    }

    static func stripRect(on screen: NSScreen?) -> NSRect {
        guard let visible = screen?.visibleFrame else {
            return NSRect(x: 0, y: 0, width: 1440, height: stripHeight)
        }
        return NSRect(x: visible.minX, y: visible.minY, width: visible.width, height: stripHeight)
    }
}
