import AppKit
import GameCore

/// 欢迎回来面板（M1）：离线时长、离线收益、期间成年的动物。
/// 只展示 `OfflineSummary`，不改状态——离线结算已在 GameSession 初始化/唤醒时完成。
final class WelcomeBackViewController: PanelContentViewController {
    private let summary: OfflineSummary
    private let onAcknowledge: () -> Void

    private let headingLabel = UIBuild.label(font: .systemFont(ofSize: 14, weight: .semibold),
                                             color: UIStyle.primaryText,
                                             alignment: .center)
    private let coinsLabel = UIBuild.label(font: .systemFont(ofSize: 12, weight: .medium),
                                           color: UIStyle.successText,
                                           alignment: .center)
    private let grownLabel = UIBuild.label(font: .systemFont(ofSize: 10.5),
                                           color: UIStyle.primaryText,
                                           alignment: .center)
    private let noteLabel = UIBuild.label(font: .systemFont(ofSize: 9.5),
                                          color: UIStyle.secondaryText,
                                          alignment: .center)

    init(session: GameSession, summary: OfflineSummary, onAcknowledge: @escaping () -> Void) {
        self.summary = summary
        self.onAcknowledge = onAcknowledge
        super.init(session: session)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        let root = NSView()
        root.wantsLayer = true

        headingLabel.stringValue = "你离开了 \(UIFmt.awayDuration(summary.awaySeconds))"
        coinsLabel.stringValue = "离线收益 +\(UIFmt.coins(summary.coinsEarned)) 金币"

        let grownAnimals = summary.grownUpAnimalIDs.compactMap { session.engine.animal(id: $0) }
        if grownAnimals.isEmpty {
            grownLabel.stringValue = "这段时间没有动物长大"
        } else {
            let names = grownAnimals.prefix(4).map(\.name).joined(separator: "、")
            let suffix = grownAnimals.count > 4 ? " 等" : ""
            grownLabel.stringValue = "长大成年 \(grownAnimals.count) 只：\(names)\(suffix)"
        }

        if summary.effectiveSeconds < summary.awaySeconds - 1 {
            let maxHours = session.config.offline.maxSeconds / 3600
            noteLabel.stringValue = "离线收益按最近 \(UIFmt.amount(maxHours)) 小时结算"
        } else {
            noteLabel.stringValue = ""
        }

        let stack = NSStackView(views: [headingLabel, coinsLabel, grownLabel, noteLabel])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 9
        stack.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(stack)

        let button = ActionButton(title: "知道了")
        button.handler = { [weak self] in self?.onAcknowledge() }
        button.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(button)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: root.topAnchor, constant: 26),
            stack.centerXAnchor.constraint(equalTo: root.centerXAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: root.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: root.trailingAnchor, constant: -16),

            button.centerXAnchor.constraint(equalTo: root.centerXAnchor),
            button.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -22),
            button.widthAnchor.constraint(equalToConstant: 96),
        ])

        view = root
    }
}
