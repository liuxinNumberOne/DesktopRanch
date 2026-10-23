import AppKit
import GameCore

/// AppKit 浮动面板的统一入口（ARCHITECTURE 7.2）：
/// - 同一时间只开一个面板；
/// - 非激活 NSPanel，点击面板本身不会激活 App；
/// - 关闭方式：面板关闭按钮、Esc、点击面板外；
/// - 底边贴牧场条上沿、水平靠屏幕右侧，约 360×280pt。
///
/// Render 只通过 `GameSession.onUIRequest` 发 `GameUIRequest`，与 UI 互不引用；
/// App/ 组合根只需创建本类并把 `handle` 接到 `session.onUIRequest`。
final class FloatingPanelController {
    private static let panelSize = NSSize(width: 360, height: 280)
    private static let rightInset: CGFloat = 12

    private let session: GameSession
    private var panel: FloatingPanel?
    private var chrome: FloatingPanelChrome?
    private var content: PanelContentViewController?
    /// `GameSession.onStateChanged` 是单值回调：面板打开期间在原有回调上串一层刷新，
    /// 关闭时恢复，避免覆盖 App/ 或其他表现层的监听。
    private var previousOnStateChanged: ((GameState) -> Void)?
    private var localMouseMonitor: Any?
    private var globalMouseMonitor: Any?
    private var keyMonitor: Any?
    private var screenObserver: NSObjectProtocol?

    init(session: GameSession) {
        self.session = session
    }

    deinit {
        close()
    }

    var isVisible: Bool {
        panel?.isVisible ?? false
    }

    func handle(_ request: GameUIRequest) {
        switch request {
        case .showShop:
            present(title: "商店", controller: ShopViewController(session: session))

        case let .showPasture(selecting: animalID):
            // 牧场面板已经开着时只切换选中项，不重建面板（右键另一只动物时会走这里）。
            if let pasture = content as? PastureViewController {
                pasture.select(animalID: animalID)
                pasture.refresh()
                return
            }
            let pasture = PastureViewController(session: session)
            pasture.select(animalID: animalID)
            present(title: "牧场", controller: pasture)

        case .showSettings:
            present(title: "设置", controller: SettingsViewController(session: session))

        case let .welcomeBack(summary):
            let controller = WelcomeBackViewController(session: session, summary: summary) { [weak self] in
                self?.close()
            }
            present(title: "欢迎回来", controller: controller)
        }
    }

    func close() {
        guard panel != nil else { return }
        restoreStateObserver()
        removeEventMonitors()
        removeScreenObserver()
        content?.view.removeFromSuperview()
        content = nil
        chrome = nil
        panel?.orderOut(nil)
        panel = nil
    }

    // MARK: - 展示

    private func present(title: String, controller: PanelContentViewController) {
        ensurePanel()
        guard let panel, let chrome else { return }

        content?.view.removeFromSuperview()
        content = nil

        chrome.setTitle(title)
        controller.view.translatesAutoresizingMaskIntoConstraints = false
        chrome.bodyView.addSubview(controller.view)
        NSLayoutConstraint.activate([
            controller.view.leadingAnchor.constraint(equalTo: chrome.bodyView.leadingAnchor),
            controller.view.trailingAnchor.constraint(equalTo: chrome.bodyView.trailingAnchor),
            controller.view.topAnchor.constraint(equalTo: chrome.bodyView.topAnchor),
            controller.view.bottomAnchor.constraint(equalTo: chrome.bodyView.bottomAnchor),
        ])
        content = controller

        refresh()
        panel.orderFrontRegardless()
    }

    private func ensurePanel() {
        guard panel == nil else { return }
        let rect = Self.panelRect()
        let panel = FloatingPanel(contentRect: rect)
        panel.onCancel = { [weak self] in self?.close() }

        let chrome = FloatingPanelChrome(frame: NSRect(origin: .zero, size: rect.size))
        chrome.autoresizingMask = [.width, .height]
        chrome.onClose = { [weak self] in self?.close() }

        panel.contentView = chrome
        self.panel = panel
        self.chrome = chrome

        installStateObserver()
        installEventMonitors()
        installScreenObserver()
    }

    private func refresh() {
        content?.refresh()
        chrome?.setWallet(session.state.wallet)
    }

    private static func panelRect() -> NSRect {
        let size = panelSize
        guard let screen = ScreenLayout.targetScreen else {
            return NSRect(x: 720, y: ScreenLayout.stripHeight, width: size.width, height: size.height)
        }
        let visible = screen.visibleFrame
        // 底边贴牧场条上沿；水平对齐牧场条右边缘（小屋），牧场缩窄/移动时面板跟着走。
        let strip = ScreenLayout.stripRect(on: screen)
        let x = max(visible.minX + 8, strip.maxX - size.width - rightInset)
        let y = min(strip.minY + ScreenLayout.stripHeight, visible.maxY - size.height)
        return NSRect(x: x.rounded(), y: y.rounded(), width: size.width, height: size.height)
    }

    // MARK: - 刷新链路

    private func installStateObserver() {
        previousOnStateChanged = session.onStateChanged
        session.onStateChanged = { [weak self] state in
            self?.previousOnStateChanged?(state)
            self?.refresh()
        }
    }

    private func restoreStateObserver() {
        guard let previous = previousOnStateChanged else {
            session.onStateChanged = nil
            return
        }
        session.onStateChanged = previous
        previousOnStateChanged = nil
    }

    // MARK: - 关闭时机

    private func installEventMonitors() {
        let outsideMask: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]

        // 应用内（牧场条、菜单栏）的点击用本地监听，其他 App 的点击用全局监听。
        // 全局监听只收鼠标事件，不需要辅助功能权限。
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: outsideMask) { [weak self] event in
            self?.closeIfClickOutsidePanel()
            return event
        }
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: outsideMask) { [weak self] _ in
            self?.closeIfClickOutsidePanel()
        }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.keyCode == 53, self.panel?.isVisible == true else { return event }
            self.close()
            return nil
        }
    }

    private func removeEventMonitors() {
        if let monitor = localMouseMonitor {
            NSEvent.removeMonitor(monitor)
            localMouseMonitor = nil
        }
        if let monitor = globalMouseMonitor {
            NSEvent.removeMonitor(monitor)
            globalMouseMonitor = nil
        }
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
    }

    private func closeIfClickOutsidePanel() {
        guard let panel, panel.isVisible else { return }
        if !panel.frame.contains(NSEvent.mouseLocation) {
            close()
        }
    }

    private func installScreenObserver() {
        guard screenObserver == nil else { return }
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self, let panel = self.panel else { return }
            panel.setFrame(Self.panelRect(), display: true)
        }
    }

    private func removeScreenObserver() {
        if let observer = screenObserver {
            NotificationCenter.default.removeObserver(observer)
            screenObserver = nil
        }
    }
}

// MARK: - 面板窗口

/// 非激活面板：能拿键盘焦点（Esc 关闭）但不激活 App。
private final class FloatingPanel: NSPanel {
    var onCancel: (() -> Void)?

    init(contentRect: NSRect) {
        super.init(contentRect: contentRect,
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered,
                   defer: false)
        isFloatingPanel = true
        level = .statusBar
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        animationBehavior = .none
        isMovableByWindowBackground = false
        becomesKeyOnlyIfNeeded = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 {
            onCancel?()
            return
        }
        super.keyDown(with: event)
    }
}

// MARK: - 面板外框

/// 自绘标题栏 + 关闭按钮 + 内容区。面板无系统标题栏，标题与关闭按钮都在这里。
private final class FloatingPanelChrome: NSView {
    let bodyView = NSView()
    private let headerView = NSView()
    private let titleLabel = UIBuild.label(font: .systemFont(ofSize: 13, weight: .semibold))
    private let walletLabel = UIBuild.label(font: .monospacedDigitSystemFont(ofSize: 11, weight: .medium),
                                            color: UIStyle.secondaryText,
                                            alignment: .right)
    private let closeButton = ActionButton(title: "")
    var onClose: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = UIStyle.panelBackground.cgColor
        layer?.cornerRadius = 10
        layer?.borderWidth = 1
        layer?.borderColor = UIStyle.panelBorder.cgColor
        layer?.masksToBounds = true

        headerView.wantsLayer = true
        headerView.layer?.backgroundColor = UIStyle.headerBackground.cgColor
        headerView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(headerView)

        let separator = NSView()
        separator.wantsLayer = true
        separator.layer?.backgroundColor = UIStyle.separator.cgColor
        separator.translatesAutoresizingMaskIntoConstraints = false
        addSubview(separator)

        bodyView.wantsLayer = true
        bodyView.layer?.backgroundColor = UIStyle.bodyBackground.cgColor
        bodyView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(bodyView)

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        headerView.addSubview(titleLabel)

        walletLabel.translatesAutoresizingMaskIntoConstraints = false
        walletLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        headerView.addSubview(walletLabel)

        closeButton.image = NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: "关闭")
        closeButton.imagePosition = .imageOnly
        closeButton.imageScaling = .scaleProportionallyDown
        closeButton.isBordered = false
        closeButton.contentTintColor = UIStyle.secondaryText
        closeButton.handler = { [weak self] in self?.onClose?() }
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        headerView.addSubview(closeButton)

        NSLayoutConstraint.activate([
            headerView.topAnchor.constraint(equalTo: topAnchor),
            headerView.leadingAnchor.constraint(equalTo: leadingAnchor),
            headerView.trailingAnchor.constraint(equalTo: trailingAnchor),
            headerView.heightAnchor.constraint(equalToConstant: 34),

            titleLabel.leadingAnchor.constraint(equalTo: headerView.leadingAnchor, constant: 12),
            titleLabel.centerYAnchor.constraint(equalTo: headerView.centerYAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: walletLabel.leadingAnchor, constant: -8),

            walletLabel.trailingAnchor.constraint(equalTo: closeButton.leadingAnchor, constant: -8),
            walletLabel.centerYAnchor.constraint(equalTo: headerView.centerYAnchor),

            closeButton.trailingAnchor.constraint(equalTo: headerView.trailingAnchor, constant: -9),
            closeButton.centerYAnchor.constraint(equalTo: headerView.centerYAnchor),
            closeButton.widthAnchor.constraint(equalToConstant: 18),
            closeButton.heightAnchor.constraint(equalToConstant: 18),

            separator.topAnchor.constraint(equalTo: headerView.bottomAnchor),
            separator.leadingAnchor.constraint(equalTo: leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: trailingAnchor),
            separator.heightAnchor.constraint(equalToConstant: 1),

            bodyView.topAnchor.constraint(equalTo: separator.bottomAnchor),
            bodyView.leadingAnchor.constraint(equalTo: leadingAnchor),
            bodyView.trailingAnchor.constraint(equalTo: trailingAnchor),
            bodyView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        setTitle("")
        setWallet(0)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setTitle(_ title: String) {
        titleLabel.stringValue = title
    }

    func setWallet(_ value: Int) {
        walletLabel.stringValue = "金币 \(UIFmt.coins(value))"
    }
}
