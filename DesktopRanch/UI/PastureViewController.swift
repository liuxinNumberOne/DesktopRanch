import AppKit
import GameCore

/// 牧场面板（M1）：顶部栏位与扩建，左侧动物列表，右侧 GDD D7 详情 + 放归。
/// 右键动物打开时由 `select(animalID:)` 选中对应动物。
final class PastureViewController: PanelContentViewController {
    private let slotsLabel = UIBuild.label(font: .systemFont(ofSize: 11, weight: .medium))
    private let slotButton = ActionButton(title: "扩建")
    private let listScroll = NSScrollView()
    private let listStack = UIBuild.verticalStack(spacing: 4)
    private var rows: [AnimalID: PastureListRowView] = [:]
    private var listSignature = ""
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
    private let releaseButton = ActionButton(title: "放归")

    override func loadView() {
        let root = NSView()
        root.wantsLayer = true

        slotsLabel.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(slotsLabel)

        slotButton.translatesAutoresizingMaskIntoConstraints = false
        slotButton.handler = { [weak self] in self?.buySlot() }
        root.addSubview(slotButton)

        listStack.orientation = .vertical
        listStack.alignment = .leading
        listStack.spacing = 4
        listScroll.drawsBackground = false
        listScroll.hasVerticalScroller = true
        listScroll.hasHorizontalScroller = false
        listScroll.autohidesScrollers = true
        listScroll.scrollerStyle = .overlay
        listScroll.borderType = .noBorder
        listScroll.documentView = listStack
        listScroll.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(listScroll)
        NSLayoutConstraint.activate([
            listStack.leadingAnchor.constraint(equalTo: listScroll.contentView.leadingAnchor),
            listStack.topAnchor.constraint(equalTo: listScroll.contentView.topAnchor),
            listStack.widthAnchor.constraint(equalTo: listScroll.contentView.widthAnchor, constant: -2),
        ])

        buildDetailView()
        detailView.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(detailView)

        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(statusLabel)

        NSLayoutConstraint.activate([
            slotsLabel.topAnchor.constraint(equalTo: root.topAnchor, constant: 8),
            slotsLabel.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 10),
            slotsLabel.trailingAnchor.constraint(lessThanOrEqualTo: slotButton.leadingAnchor, constant: -6),

            slotButton.centerYAnchor.constraint(equalTo: slotsLabel.centerYAnchor),
            slotButton.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -10),
            slotButton.widthAnchor.constraint(equalToConstant: 82),

            listScroll.topAnchor.constraint(equalTo: slotsLabel.bottomAnchor, constant: 6),
            listScroll.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 10),
            listScroll.bottomAnchor.constraint(equalTo: statusLabel.topAnchor, constant: -4),
            listScroll.widthAnchor.constraint(equalToConstant: 126),

            detailView.topAnchor.constraint(equalTo: listScroll.topAnchor),
            detailView.leadingAnchor.constraint(equalTo: listScroll.trailingAnchor, constant: 10),
            detailView.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -10),
            detailView.bottomAnchor.constraint(equalTo: listScroll.bottomAnchor),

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
        rebuildListIfNeeded()
        for (id, row) in rows {
            row.isSelected = (id == selectedID)
        }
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

    /// 列表按当前单次产币从低到高排列（与详情「产出」同口径：含幼崽/生病折减）。
    /// 同产出按入场顺序，避免排序不稳定导致行来回跳。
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

    private func rebuildListIfNeeded() {
        let engine = session.engine
        let animals = sortedByOutput(session.state.animals)
        let signature = animals.map { animal in
            "\(animal.id.rawValue):\(animal.name):\(engine.isAdult(animal) ? 1 : 0):\(engine.isSick(animal) ? 1 : 0)"
        }.joined(separator: "|")
        guard signature != listSignature else { return }
        listSignature = signature

        for view in listStack.arrangedSubviews {
            listStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        rows.removeAll()

        if animals.isEmpty {
            let empty = UIBuild.label("还没有动物", font: .systemFont(ofSize: 10.5), color: UIStyle.secondaryText)
            empty.heightAnchor.constraint(equalToConstant: 30).isActive = true
            listStack.addArrangedSubview(empty)
            return
        }

        for animal in animals {
            let speciesName = session.config.animal(id: animal.speciesID)?.name ?? animal.speciesID
            let qualityText = UIFmt.quality(animal.quality, config: session.config)
            let row = PastureListRowView(animal: animal,
                                         speciesName: speciesName,
                                         qualityText: qualityText,
                                         isAdult: engine.isAdult(animal))
            row.onSelect = { [weak self] id in self?.selectRow(id) }
            listStack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: listStack.widthAnchor).isActive = true
            rows[animal.id] = row
        }
    }

    private func selectRow(_ id: AnimalID) {
        selectedID = id
        for (rowID, row) in rows {
            row.isSelected = (rowID == id)
        }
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

// MARK: - 列表行

private final class PastureListRowView: NSView {
    private let animalID: AnimalID
    private let nameLabel: NSTextField
    private let infoLabel: NSTextField
    var onSelect: ((AnimalID) -> Void)?
    var isSelected = false {
        didSet { updateBackground() }
    }

    init(animal: AnimalState, speciesName: String, qualityText: String, isAdult: Bool) {
        animalID = animal.id
        nameLabel = UIBuild.label(animal.name, font: .systemFont(ofSize: 11, weight: .semibold))
        infoLabel = UIBuild.label("\(speciesName) · \(qualityText) · \(isAdult ? "成年" : "幼崽")",
                                  font: .systemFont(ofSize: 9.5),
                                  color: UIStyle.secondaryText)
        super.init(frame: .zero)

        wantsLayer = true
        layer?.cornerRadius = 5

        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        infoLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(nameLabel)
        addSubview(infoLabel)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 34),
            nameLabel.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            nameLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 7),
            nameLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -5),
            infoLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 0),
            infoLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 7),
            infoLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -5),
        ])
        updateBackground()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        onSelect?(animalID)
    }

    private func updateBackground() {
        layer?.backgroundColor = (isSelected ? UIStyle.selectedRowBackground : UIStyle.rowBackground).cgColor
    }
}
