import AppKit
import GameCore

/// 商店面板：动物 / 物品 / 装饰 / 设施 / 扩建五页。
/// 只发命令，价格、成长时长、产币等展示值全部从配置与引擎查询得到，不在这里写死数值。
final class ShopViewController: PanelContentViewController {
    private enum Page: Int {
        case animals
        case items
        case decorations
        case facilities
        case slots
    }

    private let segmented = NSSegmentedControl(labels: ["动物", "物品", "装饰", "设施", "扩建"],
                                               trackingMode: .selectOne,
                                               target: nil,
                                               action: nil)
    private let pageContainer = NSView()
    private let statusLabel = UIBuild.label(font: .systemFont(ofSize: 10), color: UIStyle.secondaryText)

    private var animalRows: [ShopAnimalRowView] = []
    private var itemRows: [ShopItemRowView] = []
    private var decorationRows: [ShopDecorationRowView] = []
    private var facilityRows: [ShopFacilityRowView] = []
    private var animalPage: NSView?
    private var itemPage: NSView?
    private var decorationPage: NSView?
    private var facilityPage: NSView?
    private var slotPage: NSView?

    private let slotCountLabel = UIBuild.label(font: .systemFont(ofSize: 13, weight: .semibold))
    private let slotPriceLabel = UIBuild.label(font: .systemFont(ofSize: 11))
    private let slotProgress = NSProgressIndicator()
    private let slotBuyButton = ActionButton(title: "扩建栏位")

    override func loadView() {
        let root = NSView()
        root.wantsLayer = true

        segmented.selectedSegment = Page.animals.rawValue
        segmented.target = self
        segmented.action = #selector(pageChanged)
        segmented.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(segmented)

        pageContainer.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(pageContainer)

        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(statusLabel)

        let pages = [makeAnimalPage(), makeItemPage(), makeDecorationPage(), makeFacilityPage(), makeSlotPage()]
        for page in pages {
            page.translatesAutoresizingMaskIntoConstraints = false
            pageContainer.addSubview(page)
            NSLayoutConstraint.activate([
                page.leadingAnchor.constraint(equalTo: pageContainer.leadingAnchor),
                page.trailingAnchor.constraint(equalTo: pageContainer.trailingAnchor),
                page.topAnchor.constraint(equalTo: pageContainer.topAnchor),
                page.bottomAnchor.constraint(equalTo: pageContainer.bottomAnchor),
            ])
        }
        animalPage = pages[0]
        itemPage = pages[1]
        decorationPage = pages[2]
        facilityPage = pages[3]
        slotPage = pages[4]

        NSLayoutConstraint.activate([
            segmented.topAnchor.constraint(equalTo: root.topAnchor, constant: 9),
            segmented.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 10),
            segmented.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -10),
            segmented.heightAnchor.constraint(equalToConstant: 24),

            pageContainer.topAnchor.constraint(equalTo: segmented.bottomAnchor, constant: 8),
            pageContainer.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 10),
            pageContainer.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -10),
            pageContainer.bottomAnchor.constraint(equalTo: statusLabel.topAnchor, constant: -4),

            statusLabel.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 12),
            statusLabel.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -12),
            statusLabel.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -7),
            statusLabel.heightAnchor.constraint(equalToConstant: 13),
        ])

        view = root
        applyPage()
    }

    override func refresh() {
        let state = session.state
        let slotsFull = state.animals.count >= state.unlockedSlots
        animalRows.forEach { $0.refresh(session: session, slotsFull: slotsFull) }
        itemRows.forEach { $0.refresh(session: session) }
        decorationRows.forEach { $0.refresh(session: session) }
        facilityRows.forEach { $0.refresh(session: session) }

        slotCountLabel.stringValue = "当前栏位 \(state.unlockedSlots) / \(session.config.maxSlots)"
        slotProgress.maxValue = Double(session.config.maxSlots)
        slotProgress.doubleValue = Double(state.unlockedSlots)

        if let price = session.engine.nextSlotPrice {
            slotPriceLabel.stringValue = "下一个栏位：\(UIFmt.coins(price)) 金币（当前金币 \(UIFmt.coins(state.wallet))）"
            slotBuyButton.title = "扩建栏位（\(UIFmt.coins(price))）"
            slotBuyButton.isEnabled = true
        } else {
            slotPriceLabel.stringValue = "栏位已达上限（\(session.config.maxSlots) 个）"
            slotBuyButton.title = "栏位已满"
            slotBuyButton.isEnabled = false
        }
    }

    // MARK: - 页面搭建

    private func makeAnimalPage() -> NSView {
        let stack = UIBuild.verticalStack()
        var rows: [ShopAnimalRowView] = []
        // 品种按基础价从高到低；同品种内按星级从高到低
        let speciesOrder = session.engine.availableAnimals.sorted {
            $0.price != $1.price ? $0.price > $1.price : $0.id < $1.id
        }
        let tierOrder = session.config.quality.tiers
            .filter(\.purchasable)
            .sorted { $0.stars > $1.stars }

        for species in speciesOrder {
            for tier in tierOrder {
                let row = ShopAnimalRowView(species: species, tier: tier) { [weak self] species, tier in
                    self?.buyAnimal(species: species, tier: tier)
                }
                rows.append(row)
                stack.addArrangedSubview(row)
                row.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
            }
        }
        animalRows = rows
        return UIBuild.scrollPage(document: stack)
    }

    private func makeItemPage() -> NSView {
        let stack = UIBuild.verticalStack()
        var rows: [ShopItemRowView] = []
        // 只列配置里启用的物品；苹果/蜂蜜蛋糕等未启用条目属于后续里程碑，避免出现半成品入口。
        for item in session.config.items where item.enabled {
            let row = ShopItemRowView(item: item) { [weak self] item in
                self?.handleItemButton(item: item)
            }
            rows.append(row)
            stack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        itemRows = rows
        return UIBuild.scrollPage(document: stack)
    }

    private func makeDecorationPage() -> NSView {
        let stack = UIBuild.verticalStack()
        var rows: [ShopDecorationRowView] = []
        for spec in session.config.decorations.list {
            let row = ShopDecorationRowView(
                spec: spec,
                onPlace: { [weak self] spec in self?.placeDecoration(spec: spec) },
                onRemove: { [weak self] spec in self?.removeDecoration(spec: spec) }
            )
            rows.append(row)
            stack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        decorationRows = rows
        return UIBuild.scrollPage(document: stack)
    }

    private func makeFacilityPage() -> NSView {
        let stack = UIBuild.verticalStack()
        var rows: [ShopFacilityRowView] = []
        for spec in session.config.facilities.list {
            let row = ShopFacilityRowView(spec: spec) { [weak self] spec in
                self?.handleFacilityButton(spec: spec)
            }
            rows.append(row)
            stack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        facilityRows = rows
        return UIBuild.scrollPage(document: stack)
    }

    private func handleFacilityButton(spec: GameConfig.Facilities.Facility) {        if session.engine.facilityLevel(spec.id) == nil {
            switch session.send(.buyFacility(facilityID: spec.id)) {
            case .success:
                setStatus("已购买 \(spec.name)", isError: false)
            case let .failure(error):
                setStatus(error.description, isError: true)
            }
        } else {
            switch session.send(.upgradeFacility(facilityID: spec.id)) {
            case .success:
                setStatus("\(spec.name) 已升级", isError: false)
            case let .failure(error):
                setStatus(error.description, isError: true)
            }
        }
        refresh()
    }

    private func placeDecoration(spec: GameConfig.Decoration) {
        session.onEnterDecorationMode?(spec.id)
    }

    private func removeDecoration(spec: GameConfig.Decoration) {
        switch session.send(.removeDecoration(itemID: spec.id)) {
        case .success:
            setStatus("已收回 \(spec.name)", isError: false)
        case let .failure(error):
            setStatus(error.description, isError: true)
        }
        refresh()
    }

    private func makeSlotPage() -> NSView {
        let page = NSView()

        for subview in [slotCountLabel, slotProgress, slotPriceLabel, slotBuyButton] as [NSView] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            page.addSubview(subview)
        }

        slotProgress.style = .bar
        slotProgress.isIndeterminate = false
        slotProgress.minValue = 0
        slotBuyButton.handler = { [weak self] in self?.buySlot() }

        let hint1 = UIBuild.label("每个栏位可以容纳一只动物。",
                                  font: .systemFont(ofSize: 10.5),
                                  color: UIStyle.secondaryText)
        let hint2 = UIBuild.label("放归动物会空出栏位，已扩建的栏位永久保留。",
                                  font: .systemFont(ofSize: 10.5),
                                  color: UIStyle.secondaryText)
        for hint in [hint1, hint2] {
            hint.translatesAutoresizingMaskIntoConstraints = false
            page.addSubview(hint)
        }

        NSLayoutConstraint.activate([
            slotCountLabel.topAnchor.constraint(equalTo: page.topAnchor, constant: 6),
            slotCountLabel.leadingAnchor.constraint(equalTo: page.leadingAnchor, constant: 4),

            slotProgress.topAnchor.constraint(equalTo: slotCountLabel.bottomAnchor, constant: 8),
            slotProgress.leadingAnchor.constraint(equalTo: page.leadingAnchor, constant: 4),
            slotProgress.trailingAnchor.constraint(equalTo: page.trailingAnchor, constant: -4),
            slotProgress.heightAnchor.constraint(equalToConstant: 10),

            slotPriceLabel.topAnchor.constraint(equalTo: slotProgress.bottomAnchor, constant: 10),
            slotPriceLabel.leadingAnchor.constraint(equalTo: page.leadingAnchor, constant: 4),
            slotPriceLabel.trailingAnchor.constraint(lessThanOrEqualTo: page.trailingAnchor, constant: -4),

            slotBuyButton.topAnchor.constraint(equalTo: slotPriceLabel.bottomAnchor, constant: 12),
            slotBuyButton.leadingAnchor.constraint(equalTo: page.leadingAnchor, constant: 4),
            slotBuyButton.widthAnchor.constraint(equalToConstant: 150),

            hint1.topAnchor.constraint(equalTo: slotBuyButton.bottomAnchor, constant: 14),
            hint1.leadingAnchor.constraint(equalTo: page.leadingAnchor, constant: 4),
            hint1.trailingAnchor.constraint(lessThanOrEqualTo: page.trailingAnchor, constant: -4),
            hint2.topAnchor.constraint(equalTo: hint1.bottomAnchor, constant: 2),
            hint2.leadingAnchor.constraint(equalTo: page.leadingAnchor, constant: 4),
            hint2.trailingAnchor.constraint(lessThanOrEqualTo: page.trailingAnchor, constant: -4),
        ])
        return page
    }

    // MARK: - 动作

    @objc private func pageChanged() {
        applyPage()
    }

    private func applyPage() {
        let page = Page(rawValue: segmented.selectedSegment) ?? .animals
        animalPage?.isHidden = page != .animals
        itemPage?.isHidden = page != .items
        decorationPage?.isHidden = page != .decorations
        facilityPage?.isHidden = page != .facilities
        slotPage?.isHidden = page != .slots
    }

    private func buyAnimal(species: GameConfig.Animal, tier: GameConfig.Tier) {
        // 栏位满时动物页按钮显示“扩建栏位”，这里直接走扩建，避免玩家来回切页。
        if session.state.animals.count >= session.state.unlockedSlots {
            buySlot()
            return
        }
        switch session.send(.buyAnimal(speciesID: species.id, quality: tier.quality)) {
        case .success:
            let qualityText = UIFmt.quality(tier.quality, config: session.config)
            setStatus("已购买 \(species.name)（\(qualityText)），栏位 \(session.state.animals.count)/\(session.state.unlockedSlots)",
                      isError: false)
        case let .failure(error):
            setStatus(error.description, isError: true)
        }
        refresh()
    }

    private func buySlot() {
        guard session.engine.nextSlotPrice != nil else {
            setStatus("栏位已达上限", isError: true)
            return
        }
        switch session.send(.buySlot) {
        case .success:
            setStatus("已扩建栏位，当前 \(session.state.unlockedSlots) 个", isError: false)
        case let .failure(error):
            setStatus(error.description, isError: true)
        }
        refresh()
    }

    private func handleItemButton(item: GameConfig.Item) {
        switch item.kind {
        case .food:
            assignQuickFood(item: item)
        case .medicine:
            treatAllSick(item: item)
        }
    }

    private func treatAllSick(item: GameConfig.Item) {
        let sickBefore = session.state.animals.filter { session.engine.isSick($0) }.count
        let walletBefore = session.state.wallet
        switch session.send(.treatAllSick(itemID: item.id)) {
        case .success:
            let spent = walletBefore - session.state.wallet
            let sickAfter = session.state.animals.filter { session.engine.isSick($0) }.count
            if sickAfter == 0 {
                setStatus("已治疗 \(sickBefore) 只，花费 \(UIFmt.coins(spent)) 金币", isError: false)
            } else {
                setStatus("花费 \(UIFmt.coins(spent)) 金币，还有 \(sickAfter) 只未痊愈（金币不足）", isError: true)
            }
        case let .failure(error):
            setStatus(error.description, isError: true)
        }
        refresh()
    }

    private func assignQuickFood(item: GameConfig.Item) {
        switch session.send(.setQuickFood(itemID: item.id)) {
        case .success:
            setStatus("\(item.name)已设为快捷食物", isError: false)
        case let .failure(error):
            setStatus(error.description, isError: true)
        }
        refresh()
    }

    private func setStatus(_ text: String, isError: Bool) {
        statusLabel.showStatus(text, isError: isError)
    }
}

// MARK: - 动物行

private final class ShopAnimalRowView: NSView {
    private let species: GameConfig.Animal
    private let tier: GameConfig.Tier
    private let onBuy: (GameConfig.Animal, GameConfig.Tier) -> Void
    private let titleLabel = UIBuild.label(font: .systemFont(ofSize: 11.5, weight: .semibold))
    private let detailLabel = UIBuild.label(font: .systemFont(ofSize: 9.5), color: UIStyle.secondaryText)
    private let buyButton = ActionButton(title: "购买")

    init(species: GameConfig.Animal, tier: GameConfig.Tier, onBuy: @escaping (GameConfig.Animal, GameConfig.Tier) -> Void) {
        self.species = species
        self.tier = tier
        self.onBuy = onBuy
        super.init(frame: .zero)

        wantsLayer = true
        layer?.backgroundColor = UIStyle.rowBackground.cgColor
        layer?.cornerRadius = 6

        titleLabel.stringValue = "\(species.name) · \(tier.name) \(String(repeating: "★", count: tier.stars))"
        detailLabel.stringValue = "成长 \(UIFmt.growthDuration(species.growthSeconds)) · 单次 \(UIFmt.amount(Double(species.coinAmount) * tier.coinMultiplier)) 金币 / \(UIFmt.amount(species.coinEverySeconds)) 秒"

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        detailLabel.translatesAutoresizingMaskIntoConstraints = false
        buyButton.translatesAutoresizingMaskIntoConstraints = false
        buyButton.handler = { [weak self] in
            guard let self = self else { return }
            self.onBuy(self.species, self.tier)
        }
        addSubview(titleLabel)
        addSubview(detailLabel)
        addSubview(buyButton)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 42),

            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: buyButton.leadingAnchor, constant: -6),

            detailLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            detailLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            detailLabel.trailingAnchor.constraint(lessThanOrEqualTo: buyButton.leadingAnchor, constant: -6),

            buyButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            buyButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            buyButton.widthAnchor.constraint(equalToConstant: 88),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func refresh(session: GameSession, slotsFull: Bool) {
        if slotsFull {
            if session.engine.nextSlotPrice != nil {
                buyButton.title = "扩建栏位"
                buyButton.isEnabled = true
            } else {
                buyButton.title = "栏位已满"
                buyButton.isEnabled = false
            }
        } else if let price = session.engine.price(speciesID: species.id, quality: tier.quality) {
            buyButton.title = "购买 \(UIFmt.coins(price))"
            buyButton.isEnabled = true
        } else {
            buyButton.title = "不可购买"
            buyButton.isEnabled = false
        }
    }
}

// MARK: - 物品行

private final class ShopItemRowView: NSView {
    private let item: GameConfig.Item
    private let onAssignQuickFood: (GameConfig.Item) -> Void
    private let titleLabel = UIBuild.label(font: .systemFont(ofSize: 11.5, weight: .semibold))
    private let detailLabel = UIBuild.label(font: .systemFont(ofSize: 9.5), color: UIStyle.secondaryText)
    private let quickButton = ActionButton(title: "设为快捷")

    init(item: GameConfig.Item, onAssignQuickFood: @escaping (GameConfig.Item) -> Void) {
        self.item = item
        self.onAssignQuickFood = onAssignQuickFood
        super.init(frame: .zero)

        wantsLayer = true
        layer?.backgroundColor = UIStyle.rowBackground.cgColor
        layer?.cornerRadius = 6

        titleLabel.stringValue = "\(item.name) · \(UIFmt.itemEffect(item))"

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        detailLabel.translatesAutoresizingMaskIntoConstraints = false
        quickButton.translatesAutoresizingMaskIntoConstraints = false
        quickButton.handler = { [weak self] in
            guard let self = self else { return }
            self.onAssignQuickFood(self.item)
        }
        addSubview(titleLabel)
        addSubview(detailLabel)
        addSubview(quickButton)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 42),

            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: quickButton.leadingAnchor, constant: -6),

            detailLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            detailLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            detailLabel.trailingAnchor.constraint(lessThanOrEqualTo: quickButton.leadingAnchor, constant: -6),

            quickButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            quickButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            quickButton.widthAnchor.constraint(equalToConstant: 82),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func refresh(session: GameSession) {
        let state = session.state
        let unlocked = session.engine.isItemUnlocked(item)
        let isQuick = state.quickFoodID == item.id
        let priceText = "价格 \(UIFmt.coins(item.price)) 金币"

        guard unlocked else {
            detailLabel.stringValue = "\(priceText) · 养成 \(item.unlockAdults) 只成年后解锁（当前 \(state.adultsRaised) 只）"
            quickButton.isHidden = true
            return
        }

        let sickCount = session.state.animals.filter { session.engine.isSick($0) }.count
        detailLabel.stringValue = item.kind == .medicine ? "\(priceText) · 生病 \(sickCount) 只" : priceText
        quickButton.isHidden = false

        switch item.kind {
        case .food:
            quickButton.title = isQuick ? "当前快捷" : "设为快捷"
            quickButton.isEnabled = !isQuick
        case .medicine:
            quickButton.title = "一键治疗"
            quickButton.isEnabled = sickCount > 0
        }
    }
}

// MARK: - 设施行

private final class ShopFacilityRowView: NSView {
    private let spec: GameConfig.Facilities.Facility
    private let onTap: (GameConfig.Facilities.Facility) -> Void
    private let titleLabel = UIBuild.label(font: .systemFont(ofSize: 11.5, weight: .semibold))
    private let detailLabel = UIBuild.label(font: .systemFont(ofSize: 9.5), color: UIStyle.secondaryText)
    private let actionButton = ActionButton(title: "购买")

    init(spec: GameConfig.Facilities.Facility,
         onTap: @escaping (GameConfig.Facilities.Facility) -> Void) {
        self.spec = spec
        self.onTap = onTap
        super.init(frame: .zero)

        wantsLayer = true
        layer?.backgroundColor = UIStyle.rowBackground.cgColor
        layer?.cornerRadius = 6

        titleLabel.stringValue = spec.name
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        detailLabel.translatesAutoresizingMaskIntoConstraints = false
        actionButton.translatesAutoresizingMaskIntoConstraints = false
        actionButton.handler = { [weak self] in
            guard let self else { return }
            self.onTap(self.spec)
        }
        addSubview(titleLabel)
        addSubview(detailLabel)
        addSubview(actionButton)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 42),

            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: actionButton.leadingAnchor, constant: -6),

            detailLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            detailLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            detailLabel.trailingAnchor.constraint(lessThanOrEqualTo: actionButton.leadingAnchor, constant: -6),

            actionButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            actionButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            actionButton.widthAnchor.constraint(equalToConstant: 96),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func refresh(session: GameSession) {
        let level = session.engine.facilityLevel(spec.id)
        let maxLevel = FacilitySystem.maxLevel(spec)

        if let level {
            let interval = Int(FacilitySystem.interval(spec, level: level).rounded())
            titleLabel.stringValue = "\(spec.name) · Lv\(level)/\(maxLevel)"
            detailLabel.stringValue = "每 \(interval) 秒\(effectSuffix(level: level))"

            if let price = session.engine.facilityUpgradePrice(spec.id) {
                actionButton.title = "升级 \(UIFmt.coins(price))"
                actionButton.isEnabled = session.state.wallet >= price
            } else {
                actionButton.title = "已满级"
                actionButton.isEnabled = false
            }
        } else {
            titleLabel.stringValue = spec.name
            let interval = Int(FacilitySystem.interval(spec, level: 1).rounded())
            detailLabel.stringValue = "每 \(interval) 秒\(effectSuffix(level: 1))"
            actionButton.title = "购买 \(UIFmt.coins(spec.price))"
            actionButton.isEnabled = session.state.wallet >= spec.price
        }
    }

    private func effectSuffix(level: Int) -> String {
        switch spec.id {
        case "beehive":
            return "自动收取钱袋已满的动物"
        case "broom":
            return "自动清理一坨便便"
        case "cuckoo":
            let threshold = Int((spec.feedBelow ?? 50).rounded())
            let food = level >= 2 ? "已解锁最好的食物" : "最便宜的食物"
            return "给饱腹低于 \(threshold) 的动物撒一份\(food)"
        default:
            return "自动生效"
        }
    }
}

// MARK: - 装饰行

private final class ShopDecorationRowView: NSView {
    private let spec: GameConfig.Decoration
    private let onPlace: (GameConfig.Decoration) -> Void
    private let onRemove: (GameConfig.Decoration) -> Void
    private let titleLabel = UIBuild.label(font: .systemFont(ofSize: 11.5, weight: .semibold))
    private let detailLabel = UIBuild.label(font: .systemFont(ofSize: 9.5), color: UIStyle.secondaryText)
    private let placeButton = ActionButton(title: "摆放")
    private let removeButton = ActionButton(title: "收回")

    init(spec: GameConfig.Decoration,
         onPlace: @escaping (GameConfig.Decoration) -> Void,
         onRemove: @escaping (GameConfig.Decoration) -> Void) {
        self.spec = spec
        self.onPlace = onPlace
        self.onRemove = onRemove
        super.init(frame: .zero)

        wantsLayer = true
        layer?.backgroundColor = UIStyle.rowBackground.cgColor
        layer?.cornerRadius = 6

        titleLabel.stringValue = spec.name
        for view in [titleLabel, detailLabel, placeButton, removeButton] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        placeButton.handler = { [weak self] in
            guard let self else { return }
            self.onPlace(self.spec)
        }
        removeButton.handler = { [weak self] in
            guard let self else { return }
            self.onRemove(self.spec)
        }

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 42),

            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: placeButton.leadingAnchor, constant: -6),

            detailLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            detailLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            detailLabel.trailingAnchor.constraint(lessThanOrEqualTo: placeButton.leadingAnchor, constant: -6),

            removeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            removeButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            removeButton.widthAnchor.constraint(equalToConstant: 52),

            placeButton.trailingAnchor.constraint(equalTo: removeButton.leadingAnchor, constant: -4),
            placeButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            placeButton.widthAnchor.constraint(equalToConstant: 52),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func refresh(session: GameSession) {
        let owned = session.state.decorations.filter { $0.itemID == spec.id }.count
        let refund = Int((Double(spec.price) * session.config.decorations.refundPercent / 100).rounded())
        detailLabel.stringValue = "价格 \(UIFmt.coins(spec.price)) · 已摆放 \(owned)"
        placeButton.isEnabled = session.state.wallet >= spec.price
        removeButton.title = "收回 +\(UIFmt.coins(refund))"
        removeButton.isEnabled = owned > 0
    }
}
