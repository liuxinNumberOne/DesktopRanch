import AppKit
import os

final class StatusItemController: NSObject {
    private static let logger = Logger(subsystem: "com.kaixin.DesktopRanch", category: "app")

    private let statusItem: NSStatusItem
    private let panelController: PanelController
    private let session: GameSession

    init(panelController: PanelController, session: GameSession) {
        self.panelController = panelController
        self.session = session
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        statusItem.button?.image = NSImage(systemSymbolName: "leaf.fill",
                                           accessibilityDescription: "桌面牧场")

        let menu = NSMenu()
        menu.addItem(makeItem(title: "显示/隐藏牧场", action: #selector(toggleRanch)))
        #if DEBUG
        menu.addItem(makeDebugMenuItem())
        #endif
        menu.addItem(.separator())
        menu.addItem(makeItem(title: "退出", action: #selector(quit), keyEquivalent: "q"))
        statusItem.menu = menu
    }

    private func makeItem(title: String, action: Selector, keyEquivalent: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: keyEquivalent)
        item.target = self
        return item
    }

    #if DEBUG
    private func makeDebugMenuItem() -> NSMenuItem {
        let item = NSMenuItem(title: "调试", action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        submenu.addItem(makeItem(title: "打开商店", action: #selector(debugOpenShop)))
        submenu.addItem(makeItem(title: "打开牧场面板", action: #selector(debugOpenPasture)))
        submenu.addItem(.separator())
        submenu.addItem(makeItem(title: "+100,000,000 金币", action: #selector(debugAddCoins)))
        submenu.addItem(makeItem(title: "模拟离线 24 小时", action: #selector(debugSimulateOffline)))
        submenu.addItem(makeItem(title: "重新加载配置", action: #selector(debugReloadConfig)))
        submenu.addItem(makeItem(title: "打开存档目录", action: #selector(debugOpenSaveDirectory)))
        submenu.addItem(.separator())
        submenu.addItem(makeItem(title: "重置存档并退出", action: #selector(debugResetSave)))
        item.submenu = submenu
        return item
    }

    @objc private func debugOpenShop() {
        session.onUIRequest?(.showShop)
    }

    @objc private func debugOpenPasture() {
        session.onUIRequest?(.showPasture(selecting: nil))
    }

    @objc private func debugAddCoins() {
        session.debugAddCoins(100_000_000)
    }

    @objc private func debugSimulateOffline() {
        session.debugSimulateOffline(hours: 24)
    }

    @objc private func debugReloadConfig() {
        do {
            let loaded = try ConfigLoader().load()
            session.replaceConfig(loaded.config)
            Self.logger.info("调试：配置已重新加载")
        } catch {
            Self.logger.error("调试：配置重新加载失败：\(String(describing: error), privacy: .public)")
        }
    }

    @objc private func debugOpenSaveDirectory() {
        NSWorkspace.shared.open(session.saveDirectoryURL)
    }

    @objc private func debugResetSave() {
        session.resetSaveForDebug()
        NSApp.terminate(nil)
    }
    #endif

    @objc private func toggleRanch() {
        panelController.toggle()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
