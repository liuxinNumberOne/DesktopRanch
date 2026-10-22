import AppKit
import SpriteKit

final class PanelController {
    static let stripHeight: CGFloat = 120

    private let panel: RanchPanel
    private let skView: RanchSKView
    private let scene: RanchScene
    private var passthroughTimer: Timer?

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
        panel.ignoresMouseEvents = true
    }

    func show() {
        panel.setFrame(Self.defaultRect, display: true)
        panel.orderFrontRegardless()
        startPassthroughTracking()
    }

    func toggle() {
        if panel.isVisible {
            panel.orderOut(nil)
            stopPassthroughTracking()
        } else {
            show()
        }
    }

    /// 轮询而非监听 mouseMoved：鼠标静止时动物也可能走到光标下或走开。
    private func startPassthroughTracking() {
        guard passthroughTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 20, repeats: true) { [weak self] _ in
            self?.updatePassthrough()
        }
        RunLoop.main.add(timer, forMode: .common)
        passthroughTimer = timer
    }

    private func stopPassthroughTracking() {
        passthroughTimer?.invalidate()
        passthroughTimer = nil
        panel.ignoresMouseEvents = true
    }

    private func updatePassthrough() {
        // 按住鼠标期间（如拖拽动物）保持接管，避免拖到一半事件被放行给下层 App
        if !panel.ignoresMouseEvents && NSEvent.pressedMouseButtons != 0 { return }

        let mouse = NSEvent.mouseLocation
        var interactive = false
        if panel.frame.contains(mouse) {
            let windowPoint = panel.convertPoint(fromScreen: mouse)
            interactive = skView.isInteractive(at: skView.convert(windowPoint, from: nil))
        }
        if panel.ignoresMouseEvents == interactive {
            panel.ignoresMouseEvents = !interactive
        }
    }

    /// 贴在主屏可见区域（Dock 之上）的底端条状区域
    static var defaultRect: NSRect {
        let visible = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSRect(x: visible.minX, y: visible.minY, width: visible.width, height: stripHeight)
    }
}
