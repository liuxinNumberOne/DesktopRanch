import AppKit
import GameCore

/// 牧场面板：顶部栏位与扩建，左侧正方形栏位网格（动物头像 + 病徽），
/// 右侧 GDD D7 详情（含习性文案）+ 放归。右键动物打开时由 `select(animalID:)` 选中。
final class PastureViewController: PanelContentViewController {
    private static let cellSide: CGFloat = 74
    private static let columns = 3

    private let slotsLabel = UIBuild.label(font: .systemFont(ofSize: 11, weight: .medium))
    private let slotButton = ActionButton(title: "扩建")
    private let gridScroll = NSScrollView()
    private let gridStack = UIBuild.verticalStack(spacing: 4)
    private var animalCells: [AnimalID: SlotCellView] = [:]
    private var gridSignature = ""
    private var selectedID: AnimalID?
    private let statusLabel = UIBuild.label(font: .systemFont(ofSize: 10), color: UIStyle.secondaryText)

    private let detailView = NSView()
    private let nameLabel = UIBuild.label(font: .systemFont(ofSize: 15, weight: .semibold))
    private let stageLabel = UIBuild.label(font: .systemFont(ofSize: 10, weight: .medium),
                                           color: UIStyle.secondaryText,
                                           alignment: .right)
    private let speciesValue = UIBuild.label(font: .systemFont(ofSize: 10.5))
    private let qualityValue = UIBuild.label(font: .systemFont(ofSize: 10.5))
    private let growthValue = UIBuild.label(font: .systemFont(ofSize: 10.5))
    private let fullnessValue = UIBuild.label(font: .systemFont(ofSize: 10.5))
    private let healthValue = UIBuild.label(font: .systemFont(ofSize: 10.5))
    private let productionValue = UIBuild.label(font: .systemFont(ofSize: 10.5))
    private let bagValue = UIBuild.label(font: .systemFont(ofSize: 10.5))
    private let petValue = UIBuild.label(font: .systemFont(ofSize: 10.5))
    private let habitsValue: NSTextField = {
        let label = UIBuild.label(font: .systemFont(ofSize: 10), color: UIStyle.secondaryText)
        label.lineBreakMode = .byWordWrapping
        // 长习性按需折行，不允许单行宽度把弹窗撑宽
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return label
    }()
    private let releaseButton = ActionButton(title: "放归")

    override func loadView() {
        let root = NSView()
        root.wantsLayer = true

        slotsLabel.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(slotsLabel)

        slotButton.translatesAutoresizingMaskIntoConstraints = false
        slotButton.handler = { [weak self] in self?.buySlot() }
        root.addSubview(slotButton)

        gridStack.orientation = .vertical
        gridStack.alignment = .leading
        gridStack.spacing = 4
        gridScroll.drawsBackground = false
        gridScroll.hasVerticalScroller = true
        gridScroll.hasHorizontalScroller = false
        gridScroll.autohidesScrollers = true
        gridScroll.scrollerStyle = .overlay
        gridScroll.borderType = .noBorder
        gridScroll.documentView = gridStack
        gridScroll.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(gridScroll)
        NSLayoutConstraint.activate([
            gridStack.leadingAnchor.constraint(equalTo: gridScroll.contentView.leadingAnchor),
            gridStack.topAnchor.constraint(equalTo: gridScroll.contentView.topAnchor),
            gridStack.widthAnchor.constraint(equalTo: gridScroll.contentView.widthAnchor, constant: -2),
        ])

        buildDetailView()
        detailView.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(detailView)

        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(statusLabel)

        let gridWidth = Self.cellSide * CGFloat(Self.columns) + 8
        NSLayoutConstraint.activate([
            slotsLabel.topAnchor.constraint(equalTo: root.topAnchor, constant: 8),
            slotsLabel.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 10),
            slotsLabel.trailingAnchor.constraint(lessThanOrEqualTo: slotButton.leadingAnchor, constant: -6),

            slotButton.centerYAnchor.constraint(equalTo: slotsLabel.centerYAnchor),
            slotButton.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -10),
            slotButton.widthAnchor.constraint(equalToConstant: 82),

            gridScroll.topAnchor.constraint(equalTo: slotsLabel.bottomAnchor, constant: 6),
            gridScroll.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 10),
            gridScroll.bottomAnchor.constraint(equalTo: statusLabel.topAnchor, constant: -4),
            gridScroll.widthAnchor.constraint(equalToConstant: gridWidth),

            detailView.topAnchor.constraint(equalTo: gridScroll.topAnchor),
            detailView.leadingAnchor.constraint(equalTo: gridScroll.trailingAnchor, constant: 10),
            detailView.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -10),
            detailView.bottomAnchor.constraint(equalTo: gridScroll.bottomAnchor),

            statusLabel.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 12),
            statusLabel.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -12),
            statusLabel.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -6),
            statusLabel.heightAnchor.constraint(equalToConstant: 13),
        ])

        view = root
    }

    /// 打开/切换选中动物。传 nil 时保持当前选择，没有选择则选第一只。
    func select(animalID: AnimalID?) {
        if let animalID, session.engine.animal(id: animalID) != nil {
            selectedID = animalID
        } else if selectedID == nil || selectedID.flatMap({ session.engine.animal(id: $0) }) == nil {
            selectedID = session.state.animals.first?.id
        }
    }

    override func refresh() {
        let state = session.state
        if let selectedID, session.engine.animal(id: selectedID) == nil {
            self.selectedID = state.animals.first?.id
        }
        if selectedID == nil {
            selectedID = state.animals.first?.id
        }
        rebuildGridIfNeeded()
        updateSelection()
        updateTopBar()
        updateDetail()
    }

    // MARK: - 搭建详情

    private func buildDetailView() {
        let rows: [(String, NSTextField)] = [
            ("品种", speciesValue),
            ("品质", qualityValue),
            ("成长", growthValue),
            ("饱腹", fullnessValue),
            ("健康", healthValue),
            ("产出", productionValue),
            ("钱袋", bagValue),
            ("抚摸加成", petValue),
        ]

        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        stageLabel.translatesAutoresizingMaskIntoConstraints = false
        detailView.addSubview(nameLabel)
        detailView.addSubview(stageLabel)

        var constraints: [NSLayoutConstraint] = [
            nameLabel.topAnchor.constraint(equalTo: detailView.topAnchor),
            nameLabel.leadingAnchor.constraint(equalTo: detailView.leadingAnchor),
            nameLabel.trailingAnchor.constraint(lessThanOrEqualTo: stageLabel.leadingAnchor, constant: -6),
            nameLabel.heightAnchor.constraint(equalToConstant: 20),

            stageLabel.trailingAnchor.constraint(equalTo: detailView.trailingAnchor),
            stageLabel.centerYAnchor.constraint(equalTo: nameLabel.centerYAnchor),
        ]

        var previous: NSView = nameLabel
        for (title, value) in rows {
            let titleLabel = UIBuild.label(title, font: .systemFont(ofSize: 10), color: UIStyle.secondaryText)
            let rowView = NSView()
            titleLabel.translatesAutoresizingMaskIntoConstraints = false
            value.translatesAutoresizingMaskIntoConstraints = false
            rowView.addSubview(titleLabel)
            rowView.addSubview(value)
            rowView.translatesAutoresizingMaskIntoConstraints = false
            detailView.addSubview(rowView)

            constraints += [
                rowView.topAnchor.constraint(equalTo: previous.bottomAnchor, constant: 2),
                rowView.leadingAnchor.constraint(equalTo: detailView.leadingAnchor),
                rowView.trailingAnchor.constraint(equalTo: detailView.trailingAnchor),
                rowView.heightAnchor.constraint(equalToConstant: 16),

                titleLabel.leadingAnchor.constraint(equalTo: rowView.leadingAnchor),
                titleLabel.centerYAnchor.constraint(equalTo: rowView.centerYAnchor),
                titleLabel.widthAnchor.constraint(equalToConstant: 46),

                value.leadingAnchor.constraint(equalTo: titleLabel.trailingAnchor, constant: 2),
                value.trailingAnchor.constraint(lessThanOrEqualTo: rowView.trailingAnchor),
                value.centerYAnchor.constraint(equalTo: rowView.centerYAnchor),
            ]
            previous = rowView
        }

        // 习性：多行文案，占 3 行高
        let habitsTitle = UIBuild.label("习性", font: .systemFont(ofSize: 10), color: UIStyle.secondaryText)
        let habitsRow = NSView()
        habitsTitle.translatesAutoresizingMaskIntoConstraints = false
        habitsValue.translatesAutoresizingMaskIntoConstraints = false
        habitsRow.addSubview(habitsTitle)
        habitsRow.addSubview(habitsValue)
        habitsRow.translatesAutoresizingMaskIntoConstraints = false
        detailView.addSubview(habitsRow)

        constraints += [
            habitsRow.topAnchor.constraint(equalTo: previous.bottomAnchor, constant: 2),
            habitsRow.leadingAnchor.constraint(equalTo: detailView.leadingAnchor),
            habitsRow.trailingAnchor.constraint(equalTo: detailView.trailingAnchor),
            habitsRow.heightAnchor.constraint(equalToConstant: 42),

            habitsTitle.leadingAnchor.constraint(equalTo: habitsRow.leadingAnchor),
            habitsTitle.firstBaselineAnchor.constraint(equalTo: habitsValue.firstBaselineAnchor),
            habitsTitle.widthAnchor.constraint(equalToConstant: 46),

            habitsValue.leadingAnchor.constraint(equalTo: habitsTitle.trailingAnchor, constant: 2),
            habitsValue.trailingAnchor.constraint(equalTo: habitsRow.trailingAnchor),
            habitsValue.topAnchor.constraint(equalTo: habitsRow.topAnchor, constant: 2),
        ]
        previous = habitsRow

        releaseButton.translatesAutoresizingMaskIntoConstraints = false
        releaseButton.handler = { [weak self] in self?.releaseSelected() }
        detailView.addSubview(releaseButton)
        constraints += [
            releaseButton.topAnchor.constraint(equalTo: previous.bottomAnchor, constant: 6),
            releaseButton.leadingAnchor.constraint(equalTo: detailView.leadingAnchor),
            releaseButton.widthAnchor.constraint(equalToConstant: 160),
        ]

        NSLayoutConstraint.activate(constraints)
    }

    // MARK: - 刷新

    private func updateTopBar() {
        let state = session.state
        slotsLabel.stringValue = "栏位 \(state.unlockedSlots) / \(session.config.maxSlots) · 动物 \(state.animals.count)"
        if let price = session.engine.nextSlotPrice {
            slotButton.title = "扩建 \(UIFmt.coins(price))"
            slotButton.isEnabled = true
        } else {
            slotButton.title = "已满"
            slotButton.isEnabled = false
        }
    }

    private func updateDetail() {
        let engine = session.engine
        guard let selectedID, let animal = engine.animal(id: selectedID) else {
            nameLabel.stringValue = "还没有动物"
            stageLabel.stringValue = ""
            for value in [speciesValue, qualityValue, growthValue, fullnessValue, healthValue, productionValue, bagValue, petValue] {
                value.stringValue = "—"
            }
            habitsValue.stringValue = "—"
            releaseButton.isHidden = true
            return
        }

        releaseButton.isHidden = false
        nameLabel.stringValue = animal.name
        stageLabel.stringValue = engine.isAdult(animal) ? "成年" : "幼崽"
        speciesValue.stringValue = engine.species(of: animal)?.name ?? animal.speciesID
        qualityValue.stringValue = UIFmt.quality(animal.quality, config: session.config)
        fullnessValue.stringValue = "\(Int(animal.fullness.rounded())) / 100"
        healthValue.stringValue = "\(Int(animal.health.rounded())) / 100"
        bagValue.stringValue = "\(UIFmt.coins(animal.storedCoins)) / \(UIFmt.coins(engine.bagCapacity(for: animal)))"
        releaseButton.title = "放归（返还 \(UIFmt.coins(engine.releaseRefund(for: animal))) 金币）"

        if let species = engine.species(of: animal) {
            habitsValue.stringValue = species.habits
            if engine.isAdult(animal) {
                growthValue.stringValue = "已成年"
            } else {
                let progress = min(max(animal.grownSeconds / species.growthSeconds, 0), 1)
                // 饱腹 ≥ 阈值时生长加速，剩余时间要按实际速率折算，避免显示比实际慢。
                let rate = animal.fullness >= session.config.fullness.wellFedAtLeast
                    ? session.config.fullness.wellFedGrowthMultiplier
                    : 1
                let remaining = max(0, species.growthSeconds - animal.grownSeconds) / rate
                growthValue.stringValue = "\(Int(progress * 100))% · 还需 \(UIFmt.countdown(remaining))"
            }
            productionValue.stringValue = "\(UIFmt.amount(engine.coinPerPayout(for: animal))) 金币 / \(UIFmt.amount(species.coinEverySeconds)) 秒"
        } else {
            habitsValue.stringValue = "—"
            growthValue.stringValue = "—"
            productionValue.stringValue = "—"
        }

        if let until = animal.petBuffUntil, until > Date() {
            let multiplier = UIFmt.amount(session.config.coins.petMultiplier)
            petValue.stringValue = "剩余 \(UIFmt.countdown(until.timeIntervalSinceNow))（×\(multiplier)）"
        } else {
            petValue.stringValue = "无"
        }
    }

    /// 栏位网格按当前单次产币从低到高排列（与详情「产出」同口径），其余为空/锁定格。
    /// 同产出按入场顺序，避免排序不稳定导致格子来回跳。
    private func sortedByOutput(_ animals: [AnimalState]) -> [AnimalState] {
        let engine = session.engine
        var ordered = animals.enumerated().map { (index: $0.offset, animal: $0.element) }
        ordered.sort { lhs, rhs in
            let left = engine.coinPerPayout(for: lhs.animal)
            let right = engine.coinPerPayout(for: rhs.animal)
            if left != right { return left < right }
            return lhs.index < rhs.index
        }
        return ordered.map { $0.animal }
    }

    private func rebuildGridIfNeeded() {
        let engine = session.engine
        let animals = sortedByOutput(session.state.animals)
        let unlocked = session.state.unlockedSlots
        let signature = animals.map { animal in
            "\(animal.id.rawValue):\(engine.isAdult(animal) ? 1 : 0):\(engine.isSick(animal) ? 1 : 0)"
        }.joined(separator: "|") + "#\(unlocked)"
        guard signature != gridSignature else { return }
        gridSignature = signature

        for view in gridStack.arrangedSubviews {
            gridStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        animalCells.removeAll()

        var cells: [SlotCellView] = []
        for animal in animals {
            let cell = SlotCellView(animal: animal,
                                    avatar: AnimalAvatar.image(speciesID: animal.speciesID,
                                                               isAdult: engine.isAdult(animal)),
                                    isSick: engine.isSick(animal))
            cell.onSelect = { [weak self] id in self?.selectRow(id) }
            animalCells[animal.id] = cell
            cells.append(cell)
        }
        for _ in 0..<max(unlocked - animals.count, 0) {
            cells.append(SlotCellView.empty())
        }
        let lockedCount = session.config.maxSlots - unlocked
        for index in 0..<lockedCount {
            let price = index == 0 ? session.engine.nextSlotPrice : nil
            cells.append(SlotCellView.locked(priceText: price.map { UIFmt.coins($0) }) { [weak self] in
                self?.buySlot()
            })
        }

        // 按 columns 个一行摆进网格
        var index = 0
        while index < cells.count {
            let rowCells = Array(cells[index..<min(index + Self.columns, cells.count)])
            let row = NSStackView(views: rowCells)
            row.orientation = .horizontal
            row.spacing = 4
            row.alignment = .top
            row.translatesAutoresizingMaskIntoConstraints = false
            gridStack.addArrangedSubview(row)
            index += Self.columns
        }
    }

    private func updateSelection() {
        for (id, cell) in animalCells {
            cell.isSelected = (id == selectedID)
        }
    }

    private func selectRow(_ id: AnimalID) {
        selectedID = id
        updateSelection()
        updateDetail()
    }

    // MARK: - 动作

    private func buySlot() {
        guard session.engine.nextSlotPrice != nil else {
            statusLabel.showStatus("栏位已达上限", isError: true)
            return
        }
        switch session.send(.buySlot) {
        case .success:
            statusLabel.showStatus("已扩建栏位，当前 \(session.state.unlockedSlots) 个", isError: false)
        case let .failure(error):
            statusLabel.showStatus(error.description, isError: true)
        }
        refresh()
    }

    private func releaseSelected() {
        guard let selectedID, let animal = session.engine.animal(id: selectedID) else { return }
        let name = animal.name
        let refund = session.engine.releaseRefund(for: animal)
        switch session.send(.release(selectedID)) {
        case .success:
            self.selectedID = session.state.animals.first?.id
            statusLabel.showStatus("已放归 \(name)，返还 \(UIFmt.coins(refund)) 金币（钱袋一并结算）", isError: false)
        case let .failure(error):
            statusLabel.showStatus(error.description, isError: true)
        }
        refresh()
    }
}

// MARK: - 栏位格子

private final class SlotCellView: NSView {
    var onSelect: ((AnimalID) -> Void)?
    var isSelected = false {
        didSet { updateBackground() }
    }

    private let animalID: AnimalID?

    init(animal: AnimalState, avatar: NSImage?, isSick: Bool) {
        animalID = animal.id
        super.init(frame: .zero)
        commonSetup()

        let imageView = NSImageView()
        imageView.image = avatar
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(imageView)

        let nameLabel = UIBuild.label(animal.name, font: .systemFont(ofSize: 10, weight: .semibold))
        nameLabel.alignment = .center
        nameLabel.lineBreakMode = .byTruncatingTail
        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(nameLabel)

        addSubview(sickBadge)
        sickBadge.isHidden = !isSick

        NSLayoutConstraint.activate([
            imageView.centerXAnchor.constraint(equalTo: centerXAnchor),
            imageView.topAnchor.constraint(equalTo: topAnchor, constant: 5),
            imageView.widthAnchor.constraint(equalToConstant: 48),
            imageView.heightAnchor.constraint(equalToConstant: 40),

            nameLabel.topAnchor.constraint(equalTo: imageView.bottomAnchor, constant: 3),
            nameLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 3),
            nameLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -3),

            sickBadge.topAnchor.constraint(equalTo: topAnchor, constant: 3),
            sickBadge.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -3),
        ])
    }

    static func empty() -> SlotCellView {
        let cell = SlotCellView(state: .empty)
        return cell
    }

    static func locked(priceText: String?, onTap: (() -> Void)? = nil) -> SlotCellView {
        let cell = SlotCellView(state: .locked, isLocked: true)
        if let onTap {
            cell.onTapLocked = onTap
            cell.layer?.backgroundColor = NSColor(srgbRed: 0.86, green: 0.66, blue: 0.36, alpha: 0.28).cgColor
            let label = UIBuild.label(priceText ?? "未解锁",
                                      font: .systemFont(ofSize: 10, weight: .medium),
                                      color: UIStyle.primaryText)
            label.alignment = .center
            label.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(label)
            NSLayoutConstraint.activate([
                label.centerXAnchor.constraint(equalTo: cell.centerXAnchor),
                label.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            ])
        }
        return cell
    }

    private let sickBadge: NSView = {
        let badge = NSView()
        badge.wantsLayer = true
        badge.layer?.backgroundColor = UIStyle.errorText.cgColor
        badge.layer?.cornerRadius = 7
        badge.translatesAutoresizingMaskIntoConstraints = false
        let label = UIBuild.label("病", font: .systemFont(ofSize: 8, weight: .bold), color: .white)
        label.translatesAutoresizingMaskIntoConstraints = false
        badge.addSubview(label)
        NSLayoutConstraint.activate([
            badge.widthAnchor.constraint(equalToConstant: 14),
            badge.heightAnchor.constraint(equalToConstant: 14),
            label.centerXAnchor.constraint(equalTo: badge.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: badge.centerYAnchor),
        ])
        return badge
    }()

    private var onTapLocked: (() -> Void)?

    private init(state: SlotState, isLocked: Bool = false) {
        animalID = nil
        super.init(frame: .zero)
        commonSetup()
        if state == .empty {
            let label = UIBuild.label("空", font: .systemFont(ofSize: 11), color: UIStyle.secondaryText)
            label.translatesAutoresizingMaskIntoConstraints = false
            addSubview(label)
            NSLayoutConstraint.activate([
                label.centerXAnchor.constraint(equalTo: centerXAnchor),
                label.centerYAnchor.constraint(equalTo: centerYAnchor),
            ])
        }
    }

    private enum SlotState {
        case empty, locked
    }

    private func commonSetup() {
        wantsLayer = true
        layer?.cornerRadius = 6
        layer?.borderWidth = 1
        layer?.borderColor = UIStyle.panelBorder.cgColor
        updateBackground()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: 74, height: 74)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        if let animalID {
            onSelect?(animalID)
        } else {
            onTapLocked?()
        }
    }

    private func updateBackground() {
        layer?.backgroundColor = (isSelected ? UIStyle.selectedRowBackground : UIStyle.rowBackground).cgColor
    }
}
