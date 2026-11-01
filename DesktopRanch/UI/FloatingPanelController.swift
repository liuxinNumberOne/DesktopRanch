import AppKit
import GameCore

/// AppKit 浮动面板的统一入口（ARCHITECTURE 7.2）：
/// - 一个屏幕居中的统一弹窗，标题栏下分 牧场 / 商店 / 设置 三个 tab，默认牧场；
/// - tab 内容控制器懒建缓存，切换不重建（保留各自的选中态）；
/// - 非激活 NSPanel，点击面板本身不会激活 App；
/// - 关闭方式：右上角关闭按钮、Esc——只主动关闭才消失（点击面板外不再自动关）；
/// - 欢迎回来是覆盖式内容，不占 tab。
///
/// Render 只通过 `GameSession.onUIRequest` 发 `GameUIRequest`，与 UI 互不引用；
/// App/ 组合根只需创建本类并把 `handle` 接到 `session.onUIRequest`。
final class FloatingPanelController {
    private static let panelSize = NSSize(width: 1000, height: 500)
    private static let tabTitles = ["牧场", "商店", "设置"]

    private let session: GameSession
    private var panel: FloatingPanel?
    private var chrome: FloatingPanelChrome?
    private var content: PanelContentViewController?
    /// 三个 tab 的内容控制器：面板存活期间懒建复用，关闭弹窗时整体丢弃
    private var tabControllers: [PanelContentViewController] = []
    /// 上次停留的 tab：点小屋开关弹窗时恢复（关了再开也记住）
    private var lastTabIndex = 0
    /// `GameSession.onStateChanged` 是单值回调：面板打开期间在原有回调上串一层刷新，
    /// 关闭时恢复，避免覆盖 App/ 或其他表现层的监听。
    private var previousOnStateChanged: ((GameState) -> Void)?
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
            open(tab: 1)

        case let .showPasture(selecting: animalID):
            open(tab: 0)
            if let pasture = tabControllers.first as? PastureViewController {
                pasture.select(animalID: animalID)
                refresh()
            }

        case .showSettings:
            open(tab: 2)

        case .togglePanel:
            toggle()

        case let .welcomeBack(summary):
            ensurePanel()
            let controller = WelcomeBackViewController(session: session, summary: summary) { [weak self] in
                self?.close()
            }
            show(controller: controller)
            chrome?.setTabSelection(-1, title: "欢迎回来")
        }
    }

    /// 点小屋的开关语义：可见即关，否则开在上次停留的 tab
    func toggle() {
        if isVisible {
            close()
        } else {
            open(tab: lastTabIndex)
        }
    }

    func close() {
        guard panel != nil else { return }
        restoreStateObserver()
        removeEventMonitors()
        removeScreenObserver()
        for controller in tabControllers {
            controller.view.removeFromSuperview()
        }
        content?.view.removeFromSuperview()
        content = nil
        tabControllers = []
        chrome = nil
        panel?.orderOut(nil)
        panel = nil
    }

    // MARK: - 展示

    /// 打开统一弹窗并切到指定 tab（0 牧场 / 1 商店 / 2 设置）
    private func open(tab index: Int) {
        ensurePanel()
        lastTabIndex = index
        if tabControllers.isEmpty {
            tabControllers = [
                PastureViewController(session: session),
                ShopViewController(session: session),
                SettingsViewController(session: session),
            ]
        }
        show(controller: tabControllers[index])
        chrome?.setTabSelection(index, title: Self.tabTitles[index])
    }

    private func show(controller: PanelContentViewController) {
        ensurePanel()
        guard let panel, let chrome else { return }

        content?.view.removeFromSuperview()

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
        chrome.onTabSelected = { [weak self] index in
            guard let self, self.tabControllers.indices.contains(index) else { return }
            self.lastTabIndex = index
            self.show(controller: self.tabControllers[index])
            self.chrome?.setTabSelection(index, title: Self.tabTitles[index])
        }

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
            return NSRect(x: 320, y: 200, width: size.width, height: size.height)
        }
        let visible = screen.visibleFrame
        let x = visible.minX + (visible.width - size.width) / 2
        let y = visible.minY + (visible.height - size.height) / 2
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
        // 只保留 Esc 关闭：弹窗常驻，点击面板外不再自动关（右上角 X 主动关闭）。
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.keyCode == 53, self.panel?.isVisible == true else { return event }
            self.close()
            return nil
        }
    }

    private func removeEventMonitors() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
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
            // 按住窗口空白处（非控件区）即可拖动位置；每次打开仍默认居中
            isMovableByWindowBackground = true
            becomesKeyOnlyIfNeeded = false
            collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            // 弹窗尺寸锁死：内容约束（如长文案的单行固有宽度）不得撑大窗口
            contentMinSize = contentRect.size
            contentMaxSize = contentRect.size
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

/// 自绘标题栏 + tab 分段 + 关闭按钮 + 内容区。面板无系统标题栏，标题/关闭/tab 都在这里。
private final class FloatingPanelChrome: NSView {
    let bodyView = NSView()
    private let headerView = NSView()
    private let titleLabel = UIBuild.label(font: .systemFont(ofSize: 13, weight: .semibold))
    private let walletLabel = UIBuild.label(font: .monospacedDigitSystemFont(ofSize: 11, weight: .medium),
                                            color: UIStyle.secondaryText,
                                            alignment: .right)
    private let closeButton = ActionButton(title: "")
    private let tabSegment = NSSegmentedControl(labels: ["牧场", "商店", "设置"],
                                                trackingMode: .selectOne,
                                                target: nil,
                                                action: nil)
    var onClose: (() -> Void)?
    var onTabSelected: ((Int) -> Void)?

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

        tabSegment.segmentStyle = .rounded
        tabSegment.font = .systemFont(ofSize: 11.5)
        tabSegment.target = self
        tabSegment.action = #selector(tabChanged)
        tabSegment.translatesAutoresizingMaskIntoConstraints = false
        addSubview(tabSegment)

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

            tabSegment.centerXAnchor.constraint(equalTo: centerXAnchor),
            tabSegment.topAnchor.constraint(equalTo: separator.bottomAnchor, constant: 6),
            tabSegment.bottomAnchor.constraint(lessThanOrEqualTo: bodyView.topAnchor, constant: -6),
            tabSegment.heightAnchor.constraint(equalToConstant: 22),

            bodyView.topAnchor.constraint(equalTo: separator.bottomAnchor, constant: 34),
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

    @objc private func tabChanged() {
        onTabSelected?(tabSegment.selectedSegment)
    }

    /// index < 0 表示无 tab 选中（欢迎回来覆盖态）
    func setTabSelection(_ index: Int, title: String) {
        tabSegment.isHidden = index < 0
        if index >= 0 {
            tabSegment.selectedSegment = index
        }
        setTitle(title)
    }

    func setTitle(_ title: String) {
        titleLabel.stringValue = title
    }

    func setWallet(_ value: Int) {
        walletLabel.stringValue = "金币 \(UIFmt.coins(value))"
    }
}
