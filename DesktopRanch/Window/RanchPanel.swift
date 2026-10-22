import AppKit

/// 无边框透明置顶面板，承载牧场。
/// nonactivatingPanel + becomesKeyOnlyIfNeeded：点击宠物不会抢走当前 App 的焦点。
final class RanchPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(contentRect: contentRect,
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered,
                   defer: false)
        isFloatingPanel = true
        level = .statusBar
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        becomesKeyOnlyIfNeeded = true
        hidesOnDeactivate = false
        animationBehavior = .none
        isMovableByWindowBackground = false
        // 在所有桌面 Space 可见；fullScreenAuxiliary 允许悬浮于全屏应用之上
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
    }
}
