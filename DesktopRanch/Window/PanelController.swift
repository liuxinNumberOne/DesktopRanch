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
    private var itemModeTimer: Timer?
    /// 移动鼠标会重置 10 秒超时；限制到最多每秒重建一次 Timer，避免 20Hz 轮询制造大量临时对象。
    private var lastItemModeTimerResetAt = Date.distantPast
    private var escMonitor: Any?
    private var isItemCursorPushed = false
    private var lastPickup: (itemID: GroundItemID, at: Date)?
    private var lastMouseLocation: NSPoint?
    private var lastInteractionAt = Date()
    private var currentFrameRate = 30
    /// 从商店进入投喂/用药模式时光标在面板上，必须先进入牧场条再离开才算"离开"
    private var itemModeHasEnteredStrip = false
    /// 牧场隐藏时由 App 层接上存档等副作用
    var onHide: (() -> Void)?

    private var observers: [(center: NotificationCenter, token: NSObjectProtocol)] = []
    private var isSystemAsleep = false
    private var isScreenLocked = false
    private(set) var isCollapsed = false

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
        popItemCursorIfNeeded()
    }

    func show() {
        applyScreenLayout()
        panel.orderFrontRegardless()
        markInteraction()
        updateRenderingState()
        startPassthroughTracking()
    }

    func hide() {
        exitItemMode()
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

    // MARK: - 投喂 / 用药模式

    /// 食物进投喂模式、药品进用药模式；两者都是"整条牧场接管 + 右键/Esc/10 秒退出"。
    func enterItemMode(itemID: String) {
        guard let item = session.config.item(id: itemID), item.enabled,
              session.engine.isItemUnlocked(item) else {
            scene.showToast("该物品尚未解锁")
            return
        }

        let mode: RanchScene.InputMode
        switch item.kind {
        case .food:
            mode = .feeding(itemID: itemID)
        case .medicine:
            mode = .medicine(itemID: itemID)
        }

        beginInputMode(mode, log: "进入\(item.kind == .food ? "投喂" : "用药")模式：\(itemID)")
    }

    /// 装饰摆放：整条牧场接管，点击地面落位。
    func enterDecorationMode(itemID: String) {
        guard let decoration = session.config.decoration(id: itemID) else {
            scene.showToast("未知装饰")
            return
        }
        beginInputMode(.decorating(itemID: itemID), log: "进入装饰摆放模式：\(decoration.id)")
    }

    private func beginInputMode(_ mode: RanchScene.InputMode, log: String) {
        scene.house?.setMenuExpanded(false)
        scene.setInputMode(mode)
        itemModeHasEnteredStrip = false
        lastItemModeTimerResetAt = .distantPast
        markInteraction()
        panel.ignoresMouseEvents = false
        pushItemCursorIfNeeded()
        resetItemModeTimer()
        Self.logger.info("\(log, privacy: .public)")
    }

    func exitItemMode() {
        guard case .normal = scene.inputMode else {
            scene.setInputMode(.normal)
            itemModeHasEnteredStrip = false
            stopItemModeTimer()
            popItemCursorIfNeeded()
            updatePassthrough()
            Self.logger.info("退出投喂/用药/装饰模式")
            return
        }
    }

    private func resetItemModeTimer() {
        let now = Date()
        guard now.timeIntervalSince(lastItemModeTimerResetAt) >= 1 else { return }
        lastItemModeTimerResetAt = now

        itemModeTimer?.invalidate()
        let timer = Timer(timeInterval: 10, repeats: false) { [weak self] _ in
            self?.exitItemMode()
        }
        RunLoop.main.add(timer, forMode: .common)
        itemModeTimer = timer
    }

    private func stopItemModeTimer() {
        itemModeTimer?.invalidate()
        itemModeTimer = nil
    }

    private func pushItemCursorIfNeeded() {
        guard !isItemCursorPushed else { return }
        if let texture = activeItemTexture() {
            let cgImage = texture.cgImage()
            let image = NSImage(cgImage: cgImage, size: NSSize(width: 16, height: 16))
            NSCursor(image: image, hotSpot: NSPoint(x: 8, y: 8)).push()
        } else {
            NSCursor.crosshair.push()
        }
        isItemCursorPushed = true
    }

    /// 投喂模式显示食物图标，用药模式显示药品图标，装饰模式显示装饰图标；缺图时回退十字光标。
    private func activeItemTexture() -> SKTexture? {
        switch scene.inputMode {
        case .normal:
            return nil
        case let .feeding(itemID):
            return SpriteCatalog.food(itemID: itemID)
        case let .medicine(itemID):
            return SpriteCatalog.ui(itemID)
        case let .decorating(itemID):
            return SpriteCatalog.ui("decor_\(itemID)")
        }
    }

    private func popItemCursorIfNeeded() {
        guard isItemCursorPushed else { return }
        NSCursor.pop()
        isItemCursorPushed = false
    }

    private func installEscapeMonitor() {
        escMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == 53 else { return event } // Esc
            guard let self else { return event }
            if case .normal = self.scene.inputMode { return event }
            self.exitItemMode()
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
        let inside = panel.frame.contains(mouse)
        if inside, let lastMouseLocation,
           abs(mouse.x - lastMouseLocation.x) > 1 || abs(mouse.y - lastMouseLocation.y) > 1 {
            // 只有光标在牧场条内移动才算一次操作，条外晃动不续命，空闲才能降到 5fps
            markInteraction()
            if scene.wantsFullMouseCapture {
                resetItemModeTimer()
            }
        }
        lastMouseLocation = mouse
        updateFrameRate()

        if scene.wantsFullMouseCapture {
            if inside {
                itemModeHasEnteredStrip = true
            } else if itemModeHasEnteredStrip {
                // 进入过牧场条后再离开，按 ARCHITECTURE 7 自动退出，避免长时间挡住下层窗口。
                exitItemMode()
                return
            }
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

        if let itemID = scene.hoverCoinItemID(at: viewPoint), shouldAttemptPickup(itemID) {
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

    /// 光标不在牧场条内且超过 10s 无交互才降到 10fps；光标在牧场内、投喂/用药模式或跟随时保持 30fps
    private func updateFrameRate() {
        let mouseInside = panel.frame.contains(NSEvent.mouseLocation)
        let active = scene.wantsFullMouseCapture
            || scene.isFollowing
            || mouseInside
            || Date().timeIntervalSince(lastInteractionAt) <= 10
        let target = active ? 30 : 10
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
        let rect = ScreenLayout.rect(on: ScreenLayout.targetScreen, collapsed: isCollapsed)
        panel.setFrame(rect, display: true)
        skView.frame = NSRect(origin: .zero, size: rect.size)
    }

    /// 应用设置面板的窗口偏好：置顶、牧场高度/长度/位置、显示屏幕
    func apply(settings: WindowSettings) {
        panel.level = settings.isPinned ? .statusBar : .normal
        ScreenLayout.stripHeight = settings.stripHeight
        ScreenLayout.stripWidthPercent = settings.stripWidthPercent
        ScreenLayout.horizontalAlignment = settings.horizontalAlignment
        ScreenLayout.manualScreenIndex = settings.manualScreenIndex
        scene.setAnimalScale(settings.animalScale)
        scene.setCleanMode(settings.isCleanMode)
        if settings.isPinned {
            panel.orderFrontRegardless()
        }
        applyScreenLayout()
        updatePassthrough()
    }

    /// 收起：窗口缩到路灯大小；展开：恢复整条牧场（GDD D10）
    func setCollapsed(_ collapsed: Bool) {
        guard isCollapsed != collapsed else { return }
        isCollapsed = collapsed
        if collapsed { exitItemMode() }
        scene.setCollapsed(collapsed)
        applyScreenLayout()
        updatePassthrough()
        Self.logger.info("\(collapsed ? "牧场已收起" : "牧场已展开", privacy: .public)")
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
            exitItemMode()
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
        exitItemMode()
        session.onUIRequest?(request)
    }

    func ranchScene(_ scene: RanchScene, requestedItemModeWith itemID: String) {
        enterItemMode(itemID: itemID)
    }

    func ranchScene(_ scene: RanchScene, didUseMedicine itemID: String, on animalID: AnimalID) {
        switch session.send(.useMedicine(animalID: animalID, itemID: itemID)) {
        case .success:
            scene.showToast("已用药")
        case let .failure(error):
            scene.showToast(error.description)
        }
        resetItemModeTimer()
    }

    func ranchScene(_ scene: RanchScene, didPlaceDecoration itemID: String, xPercent: Double) {
        switch session.send(.buyDecoration(itemID: itemID, xPercent: xPercent)) {
        case .success:
            let name = session.config.decoration(id: itemID)?.name ?? "装饰"
            scene.showToast("已摆放 \(name)")
            exitItemMode()
        case let .failure(error):
            scene.showToast(error.description)
        }
        resetItemModeTimer()
    }

    func ranchScene(_ scene: RanchScene, didMoveDecoration id: DecorationID, xPercent: Double) {
        if case let .failure(error) = session.send(.moveDecoration(id: id, xPercent: xPercent)) {
            scene.showToast(error.description)
        }
    }

    func ranchScene(_ scene: RanchScene, didDropFood itemID: String, at point: CGPoint) {
        switch session.send(.dropFood(itemID: itemID)) {
        case .success:
            scene.prepareFoodSpawn(at: point)
        case let .failure(error):
            scene.showToast(error.description)
        }
        resetItemModeTimer()
    }

    func ranchSceneRequestedExitItemMode(_ scene: RanchScene) {
        exitItemMode()
    }

    func ranchSceneRequestedToggleCollapse(_ scene: RanchScene) {
        setCollapsed(!isCollapsed)
    }

    func ranchScene(_ scene: RanchScene, showToast message: String) {
        scene.showToast(message)
    }
}
