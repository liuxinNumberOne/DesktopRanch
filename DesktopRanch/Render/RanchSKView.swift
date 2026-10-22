import AppKit
import SpriteKit

/// SKView 由 Metal 渲染，透明像素并不能让窗口服务器把点击放行给下层 App，
/// 真正的穿透靠 PanelController 切换 `ignoresMouseEvents`；这里只负责判定某点是否可交互。
final class RanchSKView: SKView {
    func isInteractive(at point: NSPoint) -> Bool {
        guard let ranchScene = scene as? RanchScene else { return false }
        return ranchScene.interactiveNode(at: convert(point, to: ranchScene)) != nil
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        if let ranchScene = scene as? RanchScene, ranchScene.wantsFullMouseCapture {
            return self
        }
        return isInteractive(at: point) ? self : nil
    }
}
