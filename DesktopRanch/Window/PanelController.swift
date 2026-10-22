import AppKit
import SpriteKit
import os

final class PanelController {
    private static let logger = Logger(subsystem: "com.kaixin.DesktopRanch", category: "render")

    private let panel: RanchPanel
    private let skView: RanchSKView
    private let scene: RanchScene
    private var passthroughTimer: Timer?
    private var observers: [(center: NotificationCenter, token: NSObjectProtocol)] = []
    private var isSystemAsleep = false
    private var isScreenLocked = false

    init() {
        let rect = ScreenLayout.stripRect(on: ScreenLayout.targetScreen)

        scene = RanchScene(size: rect.size)
        scene.scaleMode = .resizeFill
        scene.backgroundColor = .clear

        skView = RanchSKView(frame: NSRect(origin: .zero, size: rect.size))
        skView.autoresizingMask = [.width, .height]
        skView.allowsTransparency = true
        skView.preferredFramesPerSecond = 30
        skView.presentScene(scene)

        panel = RanchPanel(contentRect: rect)
        panel.contentView = skView
        panel.ignoresMouseEvents = true

        observeSystemEvents()
    }

    deinit {
        for observer in observers {
            observer.center.removeObserver(observer.token)
        }
    }

    func show() {
        applyScreenLayout()
        panel.orderFrontRegardless()
        updateRenderingState()
        startPassthroughTracking()
    }

    func hide() {
        panel.orderOut(nil)
        stopPassthroughTracking()
        updateRenderingState()
    }

    func toggle() {
        if panel.isVisible {
            hide()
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

    private func applyScreenLayout() {
        let rect = ScreenLayout.stripRect(on: ScreenLayout.targetScreen)
        panel.setFrame(rect, display: true)
        skView.frame = NSRect(origin: .zero, size: rect.size)
    }

    private func observeSystemEvents() {
        let center = NotificationCenter.default
        observe(center, name: NSApplication.didChangeScreenParametersNotification) { [weak self] in
            self?.handleScreenParametersChange()
        }
        observe(center, name: NSWindow.didChangeOcclusionStateNotification) { [weak self] in
            self?.updateRenderingState()
        }

        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification] {
            observe(workspace, name: name) { [weak self] in
                self?.isSystemAsleep = true
                self?.updateRenderingState()
            }
        }
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            observe(workspace, name: name) { [weak self] in
                self?.isSystemAsleep = false
                self?.updateRenderingState()
            }
        }

        // 锁屏没有公开通知常量；这两个分布式通知名是 macOS 长期沿用的事实接口。
        let distributed = DistributedNotificationCenter.default()
        observe(distributed, name: Notification.Name("com.apple.screenIsLocked")) { [weak self] in
            self?.isScreenLocked = true
            self?.updateRenderingState()
        }
        observe(distributed, name: Notification.Name("com.apple.screenIsUnlocked")) { [weak self] in
            self?.isScreenLocked = false
            self?.updateRenderingState()
        }
    }

    private func observe(_ center: NotificationCenter, name: Notification.Name, handler: @escaping () -> Void) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { _ in
            handler()
        }
        observers.append((center, token))
    }

    private func handleScreenParametersChange() {
        applyScreenLayout()
        Self.logger.info("屏幕参数变化，牧场条重排")
    }

    /// 渲染与穿透轮询只在"看得见且能用"时运行：隐藏、被遮挡、休眠、锁屏一律暂停。
    private func updateRenderingState() {
        let shouldPause = !panel.isVisible
            || !panel.occlusionState.contains(.visible)
            || isSystemAsleep
            || isScreenLocked

        if skView.isPaused != shouldPause {
            skView.isPaused = shouldPause
            if shouldPause {
                Self.logger.info("渲染暂停")
            } else {
                Self.logger.info("渲染恢复")
            }
        }

        if shouldPause {
            stopPassthroughTracking()
        } else if panel.isVisible {
            startPassthroughTracking()
        }
    }
}
