import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var panelController: PanelController?
    private var statusItemController: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let controller = PanelController()
        controller.show()
        panelController = controller
        statusItemController = StatusItemController(panelController: controller)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
