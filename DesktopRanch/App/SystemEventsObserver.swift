import AppKit
import os

/// 休眠/唤醒与退出前的存档时机。屏幕参数变化由 PanelController 自己处理。
final class SystemEventsObserver {
    private static let logger = Logger(subsystem: "com.kaixin.DesktopRanch", category: "app")

    private var observers: [(center: NotificationCenter, token: NSObjectProtocol)] = []

    init(onWillSleep: @escaping () -> Void, onDidWake: @escaping () -> Void) {
        let workspace = NSWorkspace.shared.notificationCenter
        observe(workspace, NSWorkspace.willSleepNotification) {
            onWillSleep()
        }
        observe(workspace, NSWorkspace.screensDidSleepNotification) {
            onWillSleep()
        }
        observe(workspace, NSWorkspace.didWakeNotification) {
            onDidWake()
        }
        observe(workspace, NSWorkspace.screensDidWakeNotification) {
            onDidWake()
        }
    }

    deinit {
        for observer in observers {
            observer.center.removeObserver(observer.token)
        }
    }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name, handler: @escaping () -> Void) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { _ in
            handler()
        }
        observers.append((center, token))
    }
}
