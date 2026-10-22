import AppKit

final class StatusItemController: NSObject {
    private let statusItem: NSStatusItem
    private let panelController: PanelController

    init(panelController: PanelController) {
        self.panelController = panelController
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        statusItem.button?.image = NSImage(systemSymbolName: "leaf.fill",
                                           accessibilityDescription: "桌面牧场")

        let menu = NSMenu()
        menu.addItem(makeItem(title: "显示/隐藏牧场", action: #selector(toggleRanch)))
        menu.addItem(.separator())
        menu.addItem(makeItem(title: "退出", action: #selector(quit), keyEquivalent: "q"))
        statusItem.menu = menu
    }

    private func makeItem(title: String, action: Selector, keyEquivalent: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: keyEquivalent)
        item.target = self
        return item
    }

    @objc private func toggleRanch() {
        panelController.toggle()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
