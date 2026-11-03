import AppKit
import os

final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let logger = Logger(subsystem: "com.kaixin.DesktopRanch", category: "app")

    private var panelController: PanelController?
    private var statusItemController: StatusItemController?
    private var floatingPanelController: FloatingPanelController?
    private var systemEventsObserver: SystemEventsObserver?
    private var session: GameSession?
    private var activityToken: NSObjectProtocol?
    private let saveStore = SaveStore()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // 桌面常驻：阻止 App Nap 把渲染/逻辑 tick 降频（20Hz 穿透轮询与 1s tick 必须稳定）
        activityToken = ProcessInfo.processInfo.beginActivity(options: [.userInitiatedAllowingIdleSystemSleep],
                                                              reason: "桌面牧场常驻渲染与逻辑 tick")

        guard let loaded = loadConfig() else {
            presentFatalError("内置 balance.json5 无法加载，请查看日志（subsystem com.kaixin.DesktopRanch）")
            return
        }

        do {
            let session = try GameSession(config: loaded.config, saveStore: saveStore)
            self.session = session

            // 面板接线在 start() 之前：启动后的任何 UI 请求都要有落点（启动时的离线收益只记日志，不再弹窗）
            let floating = FloatingPanelController(session: session)
            floatingPanelController = floating
            session.onUIRequest = { [weak floating] request in
                floating?.handle(request)
            }

            let controller = PanelController(session: session)
            controller.onHide = { [weak session, weak floating] in
                session?.saveNow()
                floating?.close()
            }
            session.onWindowSettingsChanged = { [weak controller] settings in
                controller?.apply(settings: settings)
            }
            controller.apply(settings: session.windowSettings)

            // 商店里点"在牧场使用"：先关面板再进模式，否则面板挡住牧场
            session.onEnterItemMode = { [weak panel = controller, weak floating] itemID in
                floating?.close()
                panel?.enterItemMode(itemID: itemID)
            }
            // 商店里点装饰"摆放"：先关面板再进入地面摆放模式
            session.onEnterDecorationMode = { [weak panel = controller, weak floating] itemID in
                floating?.close()
                panel?.enterDecorationMode(itemID: itemID)
            }
            controller.show()
            panelController = controller
            statusItemController = StatusItemController(panelController: controller, session: session)
            systemEventsObserver = SystemEventsObserver(
                onWillSleep: { [weak session] in session?.handleWillSleep() },
                onDidWake: { [weak session] in session?.handleDidWake() }
            )

            logLoadOutcome(session)
            session.start()
        } catch {
            Self.logger.error("游戏会话初始化失败：\(String(describing: error), privacy: .public)")
            presentFatalError("游戏初始化失败：\(error)")
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        session?.handleWillTerminate()
        if let activityToken {
            ProcessInfo.processInfo.endActivity(activityToken)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func loadConfig() -> LoadedGameConfig? {
        do {
            let loaded = try ConfigLoader().load()
            let source = loaded.source == .external ? "外部" : "内置"
            Self.logger.info("配置加载成功（\(source, privacy: .public)）：\(loaded.config.animals.count) 种动物、\(loaded.config.items.count) 种物品")
            if let error = loaded.externalError {
                Self.logger.error("外部配置无效，使用内置配置：\(error, privacy: .public)")
            }
            return loaded
        } catch {
            Self.logger.error("配置加载失败：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    private func logLoadOutcome(_ session: GameSession) {
        switch session.outcome {
        case .newGame:
            Self.logger.info("开新档")
        case .loaded:
            Self.logger.info("读档成功")
        case .corruptedStartedNew:
            Self.logger.error("存档损坏，已保留坏档并开新档：\(session.loadWarning ?? "-", privacy: .public)")
        }
        if let summary = session.pendingOfflineSummary {
            Self.logger.info("离线结算：离开 \(Int(summary.awaySeconds / 60)) 分钟，收益 \(summary.coinsEarned) 金币，成年 \(summary.grownUpAnimalIDs.count) 只")
        }
    }

    private func presentFatalError(_ message: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "桌面牧场无法启动"
        alert.informativeText = message
        alert.alertStyle = .critical
        alert.addButton(withTitle: "退出")
        alert.runModal()
        NSApp.terminate(nil)
    }
}
