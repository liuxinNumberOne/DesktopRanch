import AppKit
import GameCore
import SpriteKit
import os

final class PanelController {
    private static let logger = Logger(subsystem: "com.kaixin.DesktopRanch", category: "render")

    private let session: GameSession
    private let panel: RanchPanel
    private let skView: RanchSKView
    private let scene: RanchScene
    private var passthroughTimer: Timer?
    private var feedingTimer: Timer?
    private var escMonitor: Any?
    private var isFeedingCursorPushed = false
    private var lastPickup: (itemID: GroundItemID, at: Date)?
    private var lastMouseLocation: NSPoint?
    private var lastInteractionAt = Date()
    private var currentFrameRate = 30
    /// 牧场隐藏时由 App 层接上存档等副作用
    var onHide: (() -> Void)?

    private var observers: [(center: NotificationCenter, token: NSObjectProtocol)] = []
    private var isSystemAsleep = false
    private var isScreenLocked = false

    init(session: GameSession) {
        self.session = session
        let rect = ScreenLayout.stripRect(on: ScreenLayout.targetScreen)

        scene = RanchScene(size: rect.size, session: session)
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

        scene.ranchDelegate = self
        observeSystemEvents()
        installEscapeMonitor()
    }

    deinit {
        for observer in observers {
            observer.center.removeObserver(observer.token)
        }
        if let escMonitor {
            NSEvent.removeMonitor(escMonitor)
        }
        popFeedingCursorIfNeeded()
    }

    func show() {
        applyScreenLayout()
        panel.orderFrontRegardless()
        markInteraction()
        updateRenderingState()
        startPassthroughTracking()
    }

    func hide() {
        exitFeedingMode()
        onHide?()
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

    // MARK: - 投喂模式

    private func enterFeedingMode(itemID: String) {
        guard let item = session.config.item(id: itemID), item.kind == .food,
              item.enabled, session.engine.isItemUnlocked(item) else {
            scene.showToast("该食物尚未解锁")
            return
        }
        scene.house?.setMenuExpanded(false)
        scene.setInputMode(.feeding(itemID: itemID))
        markInteraction()
        panel.ignoresMouseEvents = false
        pushFeedingCursorIfNeeded()
        resetFeedingTimer()
        Self.logger.info("进入投喂模式：\(itemID, privacy: .public)")
    }

    private func exitFeedingMode() {
        guard case .feeding = scene.inputMode else { return }
        scene.setInputMode(.normal)
        stopFeedingTimer()
        popFeedingCursorIfNeeded()
        updatePassthrough()
        Self.logger.info("退出投喂模式")
    }

    private func resetFeedingTimer() {
        feedingTimer?.invalidate()
        let timer = Timer(timeInterval: 10, repeats: false) { [weak self] _ in
            self?.exitFeedingMode()
        }
        RunLoop.main.add(timer, forMode: .common)
        feedingTimer = timer
    }

    private func stopFeedingTimer() {
        feedingTimer?.invalidate()
        feedingTimer = nil
    }

    private func pushFeedingCursorIfNeeded() {
        guard !isFeedingCursorPushed else { return }
        NSCursor.crosshair.push()
        isFeedingCursorPushed = true
    }

    private func popFeedingCursorIfNeeded() {
        guard isFeedingCursorPushed else { return }
        NSCursor.pop()
        isFeedingCursorPushed = false
    }

    private func installEscapeMonitor() {
        escMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == 53 else { return event } // Esc
            guard let self, case .feeding = self.scene.inputMode else { return event }
            self.exitFeedingMode()
            return nil
        }
    }

    // MARK: - 穿透轮询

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
        if let lastMouseLocation,
           abs(mouse.x - lastMouseLocation.x) > 1 || abs(mouse.y - lastMouseLocation.y) > 1 {
            markInteraction()
        }
        lastMouseLocation = mouse
        updateFrameRate()

        let inside = panel.frame.contains(mouse)

        if scene.wantsFullMouseCapture {
            if panel.ignoresMouseEvents == inside {
                panel.ignoresMouseEvents = !inside
            }
            return
        }

        guard inside else {
            if !panel.ignoresMouseEvents { panel.ignoresMouseEvents = true }
            return
        }

        let windowPoint = panel.convertPoint(fromScreen: mouse)
        let viewPoint = skView.convert(windowPoint, from: nil)

        if let itemID = scene.pickupItemID(at: viewPoint), shouldAttemptPickup(itemID) {
            _ = session.send(.pickUp(itemID))
            return
        }

        let interactive = skView.isInteractive(at: viewPoint)
        if panel.ignoresMouseEvents == interactive {
            panel.ignoresMouseEvents = !interactive
        }
    }

    private func markInteraction() {
        lastInteractionAt = Date()
    }

    /// 空闲超过 10s 降到 15fps；投喂模式保持 30fps，避免光标/撒食反馈发滞。
    private func updateFrameRate() {
        let target: Int
        if scene.wantsFullMouseCapture {
            target = 30
        } else {
            target = Date().timeIntervalSince(lastInteractionAt) > 10 ? 15 : 30
        }
        guard currentFrameRate != target else { return }
        currentFrameRate = target
        skView.preferredFramesPerSecond = target
    }

    private func shouldAttemptPickup(_ itemID: GroundItemID) -> Bool {
        if let lastPickup, lastPickup.itemID == itemID, Date().timeIntervalSince(lastPickup.at) < 1 {
            return false
        }
        lastPickup = (itemID, Date())
        return true
    }

    // MARK: - 屏幕与系统事件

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

        if shouldPause {
            exitFeedingMode()
        }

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

extension PanelController: RanchSceneDelegate {
    func ranchScene(_ scene: RanchScene, requestedUI request: GameUIRequest) {
        exitFeedingMode()
        session.onUIRequest?(request)
    }

    func ranchScene(_ scene: RanchScene, requestedFeedingWith itemID: String) {
        enterFeedingMode(itemID: itemID)
    }

    func ranchScene(_ scene: RanchScene, didDropFood itemID: String, at point: CGPoint) {
        switch session.send(.dropFood(itemID: itemID)) {
        case .success:
            scene.prepareFoodSpawn(at: point)
        case let .failure(error):
            scene.showToast(error.description)
        }
        resetFeedingTimer()
    }

    func ranchSceneRequestedExitFeeding(_ scene: RanchScene) {
        exitFeedingMode()
    }

    func ranchScene(_ scene: RanchScene, showToast message: String) {
        scene.showToast(message)
    }
}
