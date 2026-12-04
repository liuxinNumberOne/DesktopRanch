import Foundation
import GameCore
import os

/// 牧场窗口的用户偏好（M2 只在本次运行内生效；M4 再落 UserDefaults）。
struct WindowSettings: Equatable {
    var isPinned = true
    /// 牧场条高度（小 100 / 中 120 / 大 150），默认中
    var stripHeight: CGFloat = 120
    /// nil = 自动（有扩展屏用扩展屏，否则主屏）
    var manualScreenIndex: Int?
    /// 牧场条宽度占屏幕可见宽度的百分比；设置面板可改成 50/75/100
    var stripWidthPercent: CGFloat = 100
    /// 牧场条在屏幕内的水平位置
    var horizontalAlignment: ScreenLayout.HorizontalAlignment = .center
    /// 动物显示大小：0.5 = 小（面积 1/4）、0.75 = 中、1 = 大；默认小
    var animalScale: CGFloat = 0.5
    /// 纯净模式：隐藏钱袋/便便/金币/状态气泡等打扰元素；默认开启，可在设置里关掉
    var isCleanMode = true
}

/// Render / UI 通过它向 App 层请求打开某个浮动面板；两侧互不引用，由 App 接线。
enum GameUIRequest: Equatable {
    case showShop
    case showPasture(selecting: AnimalID?)
    case showSettings
    /// 仅调试菜单"模拟离线"用：正式路径（启动/唤醒/tick 兜底）一律不弹（2026-11-03 用户决定）
    case welcomeBack(OfflineSummary)
    /// 点击小屋：弹窗已开则关、未开则开（开关语义由 FloatingPanelController 落实）
    case togglePanel
}

/// 组合根与 GameCore 之间的唯一桥梁：驱动 1s tick、分发命令、广播事件、触发存档与离线结算。
final class GameSession {
    enum LoadOutcome {
        case newGame
        case loaded
        case corruptedStartedNew
    }

    private static let logger = Logger(subsystem: "com.kaixin.DesktopRanch", category: "session")

    private(set) var engine: GameEngine
    let saveStore: SaveStore
    private let random: RandomSource
    private(set) var outcome: LoadOutcome
    private(set) var loadWarning: String?
    private(set) var pendingOfflineSummary: OfflineSummary?
    /// Render 用来判断是否需要对账刷新；每次 tick/命令成功都会 +1
    private(set) var stateRevision: UInt64 = 0

    private let clock: () -> Date
    private var tickTimer: Timer?
    private var lastAutosaveAt: Date
    private var isDirty: Bool
    private var suppressSaving = false

    var onEvents: (([GameEvent]) -> Void)?
    var onStateChanged: ((GameState) -> Void)?
    var onUIRequest: ((GameUIRequest) -> Void)?
    /// UI 请求进入投喂/用药模式（Render 的输入模式由 PanelController 持有）
    var onEnterItemMode: ((String) -> Void)?
    /// UI 请求进入装饰摆放模式
    var onEnterDecorationMode: ((String) -> Void)?
    /// 窗口偏好变化（App 层接到 PanelController 上）
    var onWindowSettingsChanged: ((WindowSettings) -> Void)?
    private(set) var windowSettings = WindowSettings()
    var onError: ((GameError) -> Void)?

    var state: GameState { engine.state }
    var config: GameConfig { engine.config }
    var saveDirectoryURL: URL { saveStore.directory }

    init(config: GameConfig,
         saveStore: SaveStore,
         clock: @escaping () -> Date = { Date() },
         random: RandomSource = SystemRandomSource()) throws {
        self.saveStore = saveStore
        self.clock = clock
        self.random = random
        lastAutosaveAt = clock()

        let now = clock()
        switch saveStore.load() {
        case let .loaded(file):
            engine = GameEngine(config: config, state: file.state, random: random)
            outcome = .loaded
            isDirty = false
        case .empty:
            let state = try NewGameFactory.make(config: config, now: now, random: random)
            engine = GameEngine(config: config, state: state, random: random)
            outcome = .newGame
            isDirty = true
        case let .corrupted(message):
            let state = try NewGameFactory.make(config: config, now: now, random: random)
            engine = GameEngine(config: config, state: state, random: random)
            outcome = .corruptedStartedNew
            loadWarning = message
            isDirty = true
        }

        if let adjustment = engine.slotLimitAdjustment {
            isDirty = true
            Self.logger.notice("栏位上限下调：自动放归 \(adjustment.releasedAnimalIDs.count, privacy: .public) 只，返还 \(adjustment.refundedCoins, privacy: .public) 金币")
        }

        let events = engine.settleOffline(now: now)
        for event in events {
            if case let .offlineSettled(summary) = event {
                pendingOfflineSummary = summary
                isDirty = true
            }
        }
        if eventContainsUnlocks(events) {
            Self.logger.info("离线期间有新物品解锁")
        }
    }

    func start() {
        if isDirty {
            saveNow()
        }
        // 启动时的离线收益已由 AppDelegate 记日志；不再自动弹"欢迎回来"（2026-11-03 用户决定）
        pendingOfflineSummary = nil
        attachTimer()
    }

    /// 设置面板改窗口偏好：更新后通知 App 层应用
    func updateWindowSettings(_ mutate: (inout WindowSettings) -> Void) {
        var settings = windowSettings
        mutate(&settings)
        guard settings != windowSettings else { return }
        windowSettings = settings
        onWindowSettingsChanged?(settings)
    }

    func stop() {
        tickTimer?.invalidate()
        tickTimer = nil
    }

    @discardableResult
    func send(_ command: GameCommand) -> Result<[GameEvent], GameError> {
        let result = engine.apply(command, now: logicalNow())
        switch result {
        case let .success(events):
            isDirty = true
            stateRevision &+= 1
            broadcast(events)
            if !eventContainsUnlocks(events) {
                // 命令改了栏位/金币等，UI 需要立即刷新
                onStateChanged?(engine.state)
            }
            return .success(events)
        case let .failure(error):
            Self.logger.error("命令失败：\(String(describing: error), privacy: .public)")
            onError?(error)
            return .failure(error)
        }
    }

    /// 设置面板"重置存档"：删档并立即开新档（不重启 App）
    func resetGame() {
        guard let newState = try? NewGameFactory.make(config: engine.config,
                                                      now: clock(),
                                                      random: random) else { return }
        saveStore.reset()
        engine = GameEngine(config: engine.config, state: newState, random: random)
        isDirty = true
        stateRevision &+= 1
        saveNow()
        onStateChanged?(engine.state)
        Self.logger.info("存档已重置")
    }

    func saveNow(waitForCompletion: Bool = false) {
        do {
            let data = try SaveCodec.encode(engine.state, savedAt: clock())
            isDirty = false
            lastAutosaveAt = clock()
            saveStore.write(data)
            if waitForCompletion { saveStore.flush() }
        } catch {
            Self.logger.error("存档编码失败：\(String(describing: error), privacy: .public)")
        }
    }

    func handleWillSleep() {
        Self.logger.info("系统即将休眠，立即存档")
        saveNow(waitForCompletion: true)
        stop()
    }

    func handleDidWake() {
        Self.logger.info("系统唤醒，结算离线")
        let events = engine.settleOffline(now: logicalNow())
        isDirty = true
        stateRevision &+= 1
        broadcast(events)
        logAndClearOfflineSummary()
        attachTimer()
    }

    func handleWillTerminate() {
        guard !suppressSaving else { return }
        saveNow(waitForCompletion: true)
    }

    #if DEBUG
    /// 调试菜单"重新加载配置"：替换规则配置但保留存档状态。
    func replaceConfig(_ newConfig: GameConfig) {
        engine.replaceConfig(newConfig)
        isDirty = true
        stateRevision &+= 1
        onStateChanged?(engine.state)
    }

    // MARK: - 调试

    func debugAddCoins(_ amount: Int) {
        engine.debugAddCoins(amount)
        isDirty = true
        stateRevision &+= 1
        onStateChanged?(engine.state)
    }

    func resetSaveForDebug() {
        suppressSaving = true
        stop()
        saveStore.reset()
        Self.logger.info("调试：已重置存档")
    }

    func debugSimulateOffline(hours: Double) {
        let events = engine.debugSimulateOffline(hours: hours, now: logicalNow())
        isDirty = true
        stateRevision &+= 1
        broadcast(events)
        // 调试菜单需要即时反馈，故保留弹窗
        if let summary = pendingOfflineSummary {
            pendingOfflineSummary = nil
            onUIRequest?(.welcomeBack(summary))
        }
        onStateChanged?(engine.state)
    }
    #endif

    // MARK: - 内部

    /// 离线结算只记日志、不打扰（2026-11-03 用户决定：欢迎回来弹窗一律不弹）。须在 broadcast 之后调用。
    private func logAndClearOfflineSummary() {
        guard let summary = pendingOfflineSummary else { return }
        pendingOfflineSummary = nil
        Self.logger.info("离线结算：离开 \(Int(summary.awaySeconds / 60)) 分钟，收益 \(summary.coinsEarned) 金币，成年 \(summary.grownUpAnimalIDs.count) 只")
    }

    private func attachTimer() {
        guard tickTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.handleTick()
        }
        RunLoop.main.add(timer, forMode: .common)
        tickTimer = timer
    }

    private func handleTick() {
        let now = logicalNow()
        let gap = now.timeIntervalSince(engine.state.lastTickAt)
        let events: [GameEvent]
        if gap > engine.config.offline.afterSeconds {
            // 休眠/挂起通知漏掉时兜底：大间隔按离线口径结算，避免在线全速补算
            Self.logger.info("tick 间隔 \(Int(gap))s 超过离线阈值，按离线结算")
            events = engine.settleOffline(now: now)
        } else {
            events = engine.tick(now: now)
        }
        isDirty = true
        stateRevision &+= 1
        broadcast(events)
        onStateChanged?(engine.state)
        logAndClearOfflineSummary()

        if clock().timeIntervalSince(lastAutosaveAt) >= 30 {
            saveNow()
        }
    }

    private func logicalNow() -> Date {
        clock()
    }

    private func broadcast(_ events: [GameEvent]) {
        guard !events.isEmpty else { return }
        for event in events {
            if case let .offlineSettled(summary) = event {
                pendingOfflineSummary = summary
            }
        }
        if eventContainsUnlocks(events) {
            onStateChanged?(engine.state)
        }
        onEvents?(events)
    }

    private func eventContainsUnlocks(_ events: [GameEvent]) -> Bool {
        events.contains { event in
            if case .unlocksChanged = event { return true }
            return false
        }
    }
}
