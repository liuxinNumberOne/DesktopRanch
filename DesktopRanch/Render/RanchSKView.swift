import AppKit
import SpriteKit

/// 点击穿透的核心：只有命中"可交互节点"（宠物、UI 层）时才吃事件，
/// 其余空白区域 hitTest 返回 nil，鼠标事件直接落到下层 App。
final class RanchSKView: SKView {
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let ranchScene = scene as? RanchScene else { return nil }
        let scenePoint = convert(point, to: ranchScene)
        return ranchScene.interactiveNode(at: scenePoint) != nil ? self : nil
    }
}
