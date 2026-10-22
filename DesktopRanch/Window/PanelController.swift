import AppKit
import SpriteKit

final class PanelController {
    static let stripHeight: CGFloat = 120

    private let panel: RanchPanel
    private let skView: RanchSKView
    private let scene: RanchScene

    init() {
        let rect = Self.defaultRect

        scene = RanchScene(size: rect.size)
        scene.scaleMode = .resizeFill
        scene.backgroundColor = .clear

        skView = RanchSKView(frame: NSRect(origin: .zero, size: rect.size))
        skView.allowsTransparency = true
        skView.preferredFramesPerSecond = 30
        skView.presentScene(scene)

        panel = RanchPanel(contentRect: rect)
        panel.contentView = skView
    }

    func show() {
        panel.setFrame(Self.defaultRect, display: true)
        panel.orderFrontRegardless()
    }

    func toggle() {
        if panel.isVisible {
            panel.orderOut(nil)
        } else {
            show()
        }
    }

    /// 贴在主屏可见区域（Dock 之上）的底端条状区域
    static var defaultRect: NSRect {
        let visible = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSRect(x: visible.minX, y: visible.minY, width: visible.width, height: stripHeight)
    }
}
