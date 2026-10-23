import AppKit
import GameCore

/// 设置面板：置顶、纯净模式、牧场高度/长度/水平位置、动物大小、显示屏幕、重置存档。
/// 面板是非激活窗口，只放点击类控件，不放需要键盘输入的内容。
final class SettingsViewController: PanelContentViewController {
    private let pinnedCheckbox = NSButton(checkboxWithTitle: "牧场始终置顶", target: nil, action: nil)
    private let cleanCheckbox = NSButton(checkboxWithTitle: "隐藏钱袋、便便、金币、状态", target: nil, action: nil)
    private let heightControl = NSSegmentedControl(labels: ["小", "中", "大"],
                                                   trackingMode: .selectOne,
                                                   target: nil,
                                                   action: nil)
    private let widthControl = NSSegmentedControl(labels: ["50%", "75%", "100%"],
                                                  trackingMode: .selectOne,
                                                  target: nil,
                                                  action: nil)
    private let alignmentControl = NSSegmentedControl(labels: ["左", "中", "右"],
                                                      trackingMode: .selectOne,
                                                      target: nil,
                                                      action: nil)
    private let screenPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let animalSizeControl = NSSegmentedControl(labels: ["小", "中", "大"],
                                                      trackingMode: .selectOne,
                                                      target: nil,
                                                      action: nil)
    private let resetButton = ActionButton(title: "重置存档")
    private let statusLabel = NSTextField(labelWithString: "")

    private static let heightOptions: [CGFloat] = [100, 120, 150]
    private static let widthOptions: [CGFloat] = [50, 75, 100]
    private static let alignmentOptions: [ScreenLayout.HorizontalAlignment] = [.left, .center, .right]
    /// 小 = 面积 1/4（线性 0.5）、中 = 0.75、大 = 1
    private static let animalScaleOptions: [CGFloat] = [0.5, 0.75, 1]

    override func loadView() {
        let root = NSView()
        root.wantsLayer = true

        pinnedCheckbox.font = .systemFont(ofSize: 11.5)
        pinnedCheckbox.contentTintColor = UIStyle.primaryText
        cleanCheckbox.font = .systemFont(ofSize: 11.5)
        cleanCheckbox.contentTintColor = UIStyle.primaryText

        heightControl.segmentStyle = .rounded
        heightControl.selectedSegment = 1

        widthControl.segmentStyle = .rounded
        widthControl.selectedSegment = 2
        alignmentControl.segmentStyle = .rounded
        alignmentControl.selectedSegment = 1

        screenPopup.font = .systemFont(ofSize: 11.5)
        animalSizeControl.segmentStyle = .rounded
        animalSizeControl.selectedSegment = 2

        pinnedCheckbox.target = self
        pinnedCheckbox.action = #selector(pinnedChanged)
        cleanCheckbox.target = self
        cleanCheckbox.action = #selector(cleanModeChanged)
        heightControl.target = self
        heightControl.action = #selector(heightChanged)
        widthControl.target = self
        widthControl.action = #selector(widthChanged)
        alignmentControl.target = self
        alignmentControl.action = #selector(alignmentChanged)
        screenPopup.target = self
        screenPopup.action = #selector(screenChanged)
        animalSizeControl.target = self
        animalSizeControl.action = #selector(animalSizeChanged)
        resetButton.handler = { [weak self] in self?.handleResetTapped() }
        statusLabel.font = .systemFont(ofSize: 10.5)
        statusLabel.textColor = UIStyle.secondaryText
        statusLabel.lineBreakMode = .byTruncatingTail

        let grid = NSGridView(views: [
            [makeTitleLabel("置顶"), pinnedCheckbox],
            [makeTitleLabel("纯净"), cleanCheckbox],
            [makeTitleLabel("牧场高度"), heightControl],
            [makeTitleLabel("牧场长度"), widthControl],
            [makeTitleLabel("水平位置"), alignmentControl],
            [makeTitleLabel("动物大小"), animalSizeControl],
            [makeTitleLabel("显示屏幕"), screenPopup],
            [makeTitleLabel("重置存档"), resetButton],
        ])
        grid.rowSpacing = 10
        grid.columnSpacing = 10
        grid.rowAlignment = .firstBaseline
        grid.column(at: 0).xPlacement = .trailing
        grid.column(at: 1).xPlacement = .leading
        grid.translatesAutoresizingMaskIntoConstraints = false

        let container = FlippedView()
        container.addSubview(grid)
        container.addSubview(statusLabel)
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: container.topAnchor, constant: 8),
            grid.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 4),
            grid.trailingAnchor.constraint(lessThanOrEqualTo: container.trailingAnchor, constant: -4),

            statusLabel.topAnchor.constraint(equalTo: grid.bottomAnchor, constant: 12),
            statusLabel.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 4),
            statusLabel.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -4),
            statusLabel.bottomAnchor.constraint(lessThanOrEqualTo: container.bottomAnchor, constant: -4),
        ])

        view = UIBuild.scrollPage(document: container)
        refresh()
    }

    override func refresh() {
        let settings = session.windowSettings

        pinnedCheckbox.state = settings.isPinned ? .on : .off
        cleanCheckbox.state = settings.isCleanMode ? .on : .off
        heightControl.selectedSegment = Self.heightOptions.firstIndex(of: settings.stripHeight) ?? 1
        widthControl.selectedSegment = Self.widthOptions.firstIndex(of: settings.stripWidthPercent) ?? 2
        alignmentControl.selectedSegment = Self.alignmentOptions.firstIndex(of: settings.horizontalAlignment) ?? 1

        screenPopup.removeAllItems()
        screenPopup.addItem(withTitle: "自动（优先扩展屏）")
        for screen in NSScreen.screens {
            screenPopup.addItem(withTitle: screen.localizedName)
        }
        if let index = settings.manualScreenIndex, index >= 0, index < NSScreen.screens.count {
            screenPopup.selectItem(at: index + 1)
        } else {
            screenPopup.selectItem(at: 0)
        }

        animalSizeControl.selectedSegment = Self.animalScaleOptions.firstIndex(of: settings.animalScale) ?? 2

        resetButton.title = "重置存档"
    }

    // MARK: - 控件事件

    @objc private func pinnedChanged() {
        session.updateWindowSettings { $0.isPinned = pinnedCheckbox.state == .on }
    }

    @objc private func cleanModeChanged() {
        session.updateWindowSettings { $0.isCleanMode = cleanCheckbox.state == .on }
    }

    @objc private func heightChanged() {
        let index = heightControl.selectedSegment
        guard Self.heightOptions.indices.contains(index) else { return }
        session.updateWindowSettings { $0.stripHeight = Self.heightOptions[index] }
    }

    @objc private func widthChanged() {
        let index = widthControl.selectedSegment
        guard Self.widthOptions.indices.contains(index) else { return }
        session.updateWindowSettings { $0.stripWidthPercent = Self.widthOptions[index] }
    }

    @objc private func alignmentChanged() {
        let index = alignmentControl.selectedSegment
        guard Self.alignmentOptions.indices.contains(index) else { return }
        session.updateWindowSettings { $0.horizontalAlignment = Self.alignmentOptions[index] }
    }

    @objc private func animalSizeChanged() {
        let index = animalSizeControl.selectedSegment
        guard Self.animalScaleOptions.indices.contains(index) else { return }
        session.updateWindowSettings { $0.animalScale = Self.animalScaleOptions[index] }
    }

    @objc private func screenChanged() {
        let selection = screenPopup.indexOfSelectedItem
        session.updateWindowSettings {
            $0.manualScreenIndex = selection <= 0 ? nil : selection - 1
        }
    }

    /// 重置存档是不可恢复操作：弹出输入框，必须原样输入「重置存档」才执行。
    /// 面板本身是非激活窗口，这里会临时激活 App 以接收键盘输入，确认后立即失活。
    private func handleResetTapped() {
        NSApp.activate(ignoringOtherApps: true)

        let alert = NSAlert()
        alert.messageText = "重置存档"
        alert.informativeText = "会清空金币、动物与栏位，且无法恢复。\n请输入「重置存档」确认。"
        alert.alertStyle = .critical
        alert.addButton(withTitle: "重置")
        alert.addButton(withTitle: "取消")

        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 220, height: 24))
        field.placeholderString = "重置存档"
        alert.accessoryView = field
        alert.window.initialFirstResponder = field

        let response = alert.runModal()
        guard response == .alertFirstButtonReturn else { return }

        let typed = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard typed == "重置存档" else {
            showStatus("输入不匹配，未重置存档。", isError: true)
            return
        }

        session.resetGame()
        showStatus("已重置存档，重新开始。", isError: false)
        refresh()
    }

    private func showStatus(_ text: String, isError: Bool) {
        statusLabel.stringValue = text
        statusLabel.textColor = isError ? UIStyle.errorText : UIStyle.successText
    }

    // MARK: - 布局小工具

    private func makeTitleLabel(_ text: String) -> NSTextField {
        let label = UIBuild.label(text, font: .systemFont(ofSize: 11.5, weight: .medium))
        label.setContentHuggingPriority(.required, for: .horizontal)
        return label
    }
}
