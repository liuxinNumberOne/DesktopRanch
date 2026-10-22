import AppKit

/// M1 设置占位面板（ARCHITECTURE 7.2：设置基础项属于 M2）。
/// 明确不放半成品开关，避免玩家以为功能已生效。
final class SettingsViewController: PanelContentViewController {
    override func loadView() {
        let root = NSView()
        root.wantsLayer = true

        let titleLabel = UIBuild.label("设置将在后续版本提供",
                                       font: .systemFont(ofSize: 14, weight: .semibold),
                                       color: UIStyle.primaryText,
                                       alignment: .center)
        let detailLabel = UIBuild.label("置顶开关、牧场高度、屏幕选择等选项会在后续版本加入。",
                                        font: .systemFont(ofSize: 10.5),
                                        color: UIStyle.secondaryText,
                                        alignment: .center)

        let stack = NSStackView(views: [titleLabel, detailLabel])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: root.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: root.centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: root.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: root.trailingAnchor, constant: -16),
        ])

        view = root
    }
}
