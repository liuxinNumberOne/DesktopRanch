import AppKit
import GameCore

/// 商店面板：动物 / 物品 / 装饰 / 设施 / 扩建五页。
/// 动物页为「左物种列表 + 右详情（习性 / 数值 / 品质选择 / 购买）」；
/// 其余行带头像图标。只发命令，价格、成长时长、产币等展示值全部从配置与引擎查询，
/// 不在这里写死数值。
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

    private var speciesRows: [ShopSpeciesRowView] = []
    private var selectedSpecies: GameConfig.Animal?
    private var selectedTier: GameConfig.Tier?
    private var itemRows: [ShopItemRowView] = []
    private var decorationRows: [ShopDecorationRowView] = []
    private var facilityRows: [ShopFacilityRowView] = []
    private var animalPage: NSView?
    private var itemPage: NSView?
    private var decorationPage: NSView?
    private var facilityPage: NSView?
    private var slotPage: NSView?

    // 动物详情区
    private let detailAvatar = NSImageView()
    private let detailNameLabel = UIBuild.label(font: .systemFont(ofSize: 15, weight: .semibold))
    private let habitsDetailValue: NSTextField = {
        let label = UIBuild.label(font: .systemFont(ofSize: 10), color: UIStyle.secondaryText)
        label.lineBreakMode = .byWordWrapping
        // 长习性（如大熊猫 60 字）按需折行，不允许单行宽度把弹窗撑宽
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return label
    }()
    private let growthDetailLabel = UIBuild.label(font: .systemFont(ofSize: 10.5))
    private let productionDetailLabel = UIBuild.label(font: .systemFont(ofSize: 10.5))
    private let bagDetailLabel = UIBuild.label(font: .systemFont(ofSize: 10.5))
    private let qualitySegment = NSSegmentedControl(labels: [], trackingMode: .selectOne, target: nil, action: nil)
    private let priceLabel = UIBuild.label(font: .systemFont(ofSize: 11, weight: .medium))
    private let buyButton = ActionButton(title: "购买")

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
        speciesRows.forEach { $0.refresh(session: session) }
        itemRows.forEach { $0.refresh(session: session) }
        decorationRows.forEach { $0.refresh(session: session) }
        facilityRows.forEach { $0.refresh(session: session) }
        refreshAnimalDetail()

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

    // MARK: - 动物页（列表 + 详情）

    private func makeAnimalPage() -> NSView {
        let page = NSView()

        let listStack = UIBuild.verticalStack(spacing: 4)
        // 品种按基础价从高到低
        let speciesOrder = session.engine.availableAnimals.sorted {
            $0.price != $1.price ? $0.price > $1.price : $0.id < $1.id
        }
        var rows: [ShopSpeciesRowView] = []
        for species in speciesOrder {
            let row = ShopSpeciesRowView(species: species) { [weak self] species in
                self?.selectSpecies(species)
            }
            rows.append(row)
            listStack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: listStack.widthAnchor).isActive = true
        }
        speciesRows = rows
        let listScroll = UIBuild.scrollPage(document: listStack)
        listScroll.translatesAutoresizingMaskIntoConstraints = false
        page.addSubview(listScroll)

        buildAnimalDetail()
        detailView.translatesAutoresizingMaskIntoConstraints = false
        page.addSubview(detailView)

        NSLayoutConstraint.activate([
            listScroll.topAnchor.constraint(equalTo: page.topAnchor),
            listScroll.leadingAnchor.constraint(equalTo: page.leadingAnchor),
            listScroll.bottomAnchor.constraint(equalTo: page.bottomAnchor),
            listScroll.widthAnchor.constraint(equalToConstant: 216),

            detailView.topAnchor.constraint(equalTo: page.topAnchor),
            detailView.leadingAnchor.constraint(equalTo: listScroll.trailingAnchor, constant: 10),
            detailView.trailingAnchor.constraint(equalTo: page.trailingAnchor),
            detailView.bottomAnchor.constraint(equalTo: page.bottomAnchor),
        ])

        if selectedSpecies == nil {
            selectedSpecies = speciesOrder.first
        }
        selectedTier = purchasableTiers.max { $0.stars < $1.stars }
        return page
    }

    private var purchasableTiers: [GameConfig.Tier] {
        session.config.quality.tiers
            .filter(\.purchasable)
            .sorted { $0.stars < $1.stars }
    }

    private let detailView = NSView()

    private func buildAnimalDetail() {
        for subview in [detailAvatar, detailNameLabel] as [NSView] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            detailView.addSubview(subview)
        }
        detailAvatar.imageScaling = .scaleProportionallyUpOrDown

        qualitySegment.segmentStyle = .rounded
        qualitySegment.font = .systemFont(ofSize: 10)
        qualitySegment.target = self
        qualitySegment.action = #selector(qualityChanged)
        qualitySegment.translatesAutoresizingMaskIntoConstraints = false
        detailView.addSubview(qualitySegment)

        let habitsTitle = UIBuild.label("习性", font: .systemFont(ofSize: 10), color: UIStyle.secondaryText)
        let growthTitle = UIBuild.label("成长", font: .systemFont(ofSize: 10), color: UIStyle.secondaryText)
        let productionTitle = UIBuild.label("产出", font: .systemFont(ofSize: 10), color: UIStyle.secondaryText)
        let bagTitle = UIBuild.label("钱袋", font: .systemFont(ofSize: 10), color: UIStyle.secondaryText)
        for view in [habitsTitle, growthTitle, productionTitle, bagTitle] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            detailView.addSubview(view)
        }
        for view in [habitsDetailValue, growthDetailLabel, productionDetailLabel, bagDetailLabel] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            detailView.addSubview(view)
        }
        habitsDetailValue.setContentCompressionResistancePriority(.defaultLow, for: .vertical)

        priceLabel.translatesAutoresizingMaskIntoConstraints = false
        detailView.addSubview(priceLabel)
        buyButton.translatesAutoresizingMaskIntoConstraints = false
        buyButton.handler = { [weak self] in self?.buySelectedAnimal() }
        detailView.addSubview(buyButton)

        NSLayoutConstraint.activate([
            detailAvatar.topAnchor.constraint(equalTo: detailView.topAnchor),
            detailAvatar.leadingAnchor.constraint(equalTo: detailView.leadingAnchor),
            detailAvatar.widthAnchor.constraint(equalToConstant: 56),
            detailAvatar.heightAnchor.constraint(equalToConstant: 56),

            detailNameLabel.leadingAnchor.constraint(equalTo: detailAvatar.trailingAnchor, constant: 10),
            detailNameLabel.trailingAnchor.constraint(lessThanOrEqualTo: detailView.trailingAnchor),
            detailNameLabel.topAnchor.constraint(equalTo: detailView.topAnchor, constant: 4),

            qualitySegment.topAnchor.constraint(equalTo: detailNameLabel.bottomAnchor, constant: 6),
            qualitySegment.leadingAnchor.constraint(equalTo: detailAvatar.trailingAnchor, constant: 10),
            qualitySegment.trailingAnchor.constraint(lessThanOrEqualTo: detailView.trailingAnchor),
            qualitySegment.heightAnchor.constraint(equalToConstant: 20),

            habitsTitle.topAnchor.constraint(equalTo: detailAvatar.bottomAnchor, constant: 10),
            habitsTitle.leadingAnchor.constraint(equalTo: detailView.leadingAnchor),
            habitsTitle.widthAnchor.constraint(equalToConstant: 30),

            habitsDetailValue.topAnchor.constraint(equalTo: habitsTitle.topAnchor),
            habitsDetailValue.leadingAnchor.constraint(equalTo: habitsTitle.trailingAnchor, constant: 4),
            habitsDetailValue.trailingAnchor.constraint(equalTo: detailView.trailingAnchor),
            habitsDetailValue.heightAnchor.constraint(equalToConstant: 52),

            growthTitle.topAnchor.constraint(equalTo: habitsDetailValue.bottomAnchor, constant: 6),
            growthTitle.leadingAnchor.constraint(equalTo: detailView.leadingAnchor),
            growthTitle.widthAnchor.constraint(equalToConstant: 30),
            growthDetailLabel.leadingAnchor.constraint(equalTo: growthTitle.trailingAnchor, constant: 4),
            growthDetailLabel.firstBaselineAnchor.constraint(equalTo: growthTitle.firstBaselineAnchor),
            growthDetailLabel.trailingAnchor.constraint(lessThanOrEqualTo: detailView.trailingAnchor),

            productionTitle.topAnchor.constraint(equalTo: growthTitle.bottomAnchor, constant: 4),
            productionTitle.leadingAnchor.constraint(equalTo: detailView.leadingAnchor),
            productionTitle.widthAnchor.constraint(equalToConstant: 30),
            productionDetailLabel.leadingAnchor.constraint(equalTo: productionTitle.trailingAnchor, constant: 4),
            productionDetailLabel.firstBaselineAnchor.constraint(equalTo: productionTitle.firstBaselineAnchor),
            productionDetailLabel.trailingAnchor.constraint(lessThanOrEqualTo: detailView.trailingAnchor),

            bagTitle.topAnchor.constraint(equalTo: productionTitle.bottomAnchor, constant: 4),
            bagTitle.leadingAnchor.constraint(equalTo: detailView.leadingAnchor),
            bagTitle.widthAnchor.constraint(equalToConstant: 30),
            bagDetailLabel.leadingAnchor.constraint(equalTo: bagTitle.trailingAnchor, constant: 4),
            bagDetailLabel.firstBaselineAnchor.constraint(equalTo: bagTitle.firstBaselineAnchor),
            bagDetailLabel.trailingAnchor.constraint(lessThanOrEqualTo: detailView.trailingAnchor),

            priceLabel.topAnchor.constraint(equalTo: bagDetailLabel.bottomAnchor, constant: 12),
            priceLabel.leadingAnchor.constraint(equalTo: detailView.leadingAnchor),

            buyButton.topAnchor.constraint(equalTo: priceLabel.bottomAnchor, constant: 8),
            buyButton.leadingAnchor.constraint(equalTo: detailView.leadingAnchor),
            buyButton.widthAnchor.constraint(equalToConstant: 150),
        ])
    }

    private func selectSpecies(_ species: GameConfig.Animal) {
        selectedSpecies = species
        speciesRows.forEach { $0.isSelected = ($0.species.id == species.id) }
        refreshAnimalDetail()
    }

    @objc private func qualityChanged() {
        let tiers = purchasableTiers
        guard qualitySegment.selectedSegment >= 0, qualitySegment.selectedSegment < tiers.count else { return }
        selectedTier = tiers[qualitySegment.selectedSegment]
        refreshAnimalDetail()
    }

    private func refreshAnimalDetail() {
        guard let species = selectedSpecies,
              session.engine.availableAnimals.contains(where: { $0.id == species.id }) else {
            detailAvatar.image = nil
            detailNameLabel.stringValue = "暂无可购买动物"
            habitsDetailValue.stringValue = "—"
            growthDetailLabel.stringValue = "—"
            productionDetailLabel.stringValue = "—"
            bagDetailLabel.stringValue = "—"
            priceLabel.stringValue = ""
            buyButton.isHidden = true
            return
        }
        buyButton.isHidden = false

        let tiers = purchasableTiers
        if qualitySegment.segmentCount != tiers.count {
            qualitySegment.segmentCount = tiers.count
            for (index, entry) in tiers.enumerated() {
                qualitySegment.setLabel("\(String(repeating: "★", count: entry.stars))\(entry.name)", forSegment: index)
            }
        }
        if let selectedTier, let index = tiers.firstIndex(where: { $0.quality == selectedTier.quality }) {
            qualitySegment.selectedSegment = index
        } else {
            qualitySegment.selectedSegment = 0
            selectedTier = tiers.first
        }
        guard let tier = selectedTier ?? tiers.first else { return }

        detailAvatar.image = AnimalAvatar.image(speciesID: species.id, isAdult: true)
        detailNameLabel.stringValue = species.name
        habitsDetailValue.stringValue = species.habits
        growthDetailLabel.stringValue = UIFmt.growthDuration(species.growthSeconds)
        let perPayout = Double(species.coinAmount) * tier.coinMultiplier
        productionDetailLabel.stringValue = "\(UIFmt.amount(perPayout)) 金币 / \(UIFmt.amount(species.coinEverySeconds)) 秒"
        bagDetailLabel.stringValue = "容量 \(UIFmt.coins(species.coinAmount * species.bagPayouts))"

        let slotsFull = session.state.animals.count >= session.state.unlockedSlots
        if slotsFull {
            if session.engine.nextSlotPrice != nil {
                buyButton.title = "扩建栏位"
                buyButton.isEnabled = true
            } else {
                buyButton.title = "栏位已满"
                buyButton.isEnabled = false
            }
        } else if let price = session.engine.price(speciesID: species.id, quality: tier.quality) {
            priceLabel.stringValue = "\(tier.name)品质：\(UIFmt.coins(price)) 金币（当前金币 \(UIFmt.coins(session.state.wallet))）"
            buyButton.title = "购买 \(UIFmt.coins(price))"
            buyButton.isEnabled = session.state.wallet >= price
        } else {
            priceLabel.stringValue = "该品质暂不可购买"
            buyButton.title = "不可购买"
            buyButton.isEnabled = false
        }
    }

    // MARK: - 其余页面

    private func makeItemPage() -> NSView {
        let stack = UIBuild.verticalStack()
        var rows: [ShopItemRowView] = []
        // 只列配置里启用的物品；苹果/蜂蜜蛋糕等未启用条目属于后续里程碑，避免出现半成品入口。
        for item in session.config.items where item.enabled {
            let row = ShopItemRowView(
                item: item,
                onQuickAction: { [weak self] item in self?.handleItemButton(item: item) },
                onDrop: { [weak self] item in self?.dropItem(item: item) }
            )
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
                onAdd: { [weak self] spec in self?.addDecoration(spec: spec) },
                onRemove: { [weak self] spec in self?.removeDecoration(spec: spec) }
            )
            rows.append(row)
            stack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        decorationRows = rows
        return UIBuild.scrollPage(document: stack)
    }

    /// 摆放 +1：不进摆放模式、不关弹窗，直接在活动区随机落位——
    /// 尽量避开现有装饰的空位，试不出空位就纯随机（摆满后允许重叠）。
    private func addDecoration(spec: GameConfig.Decoration) {
        let existing = session.state.decorations.map(\.xPercent)
        let xPercent = Self.randomXPercent(avoiding: existing)
        switch session.send(.buyDecoration(itemID: spec.id, xPercent: xPercent)) {
        case .success:
            let owned = session.state.decorations.filter { $0.itemID == spec.id }.count
            setStatus("已在牧场摆放 \(spec.name)（现共 \(owned) 个）", isError: false)
        case let .failure(error):
            setStatus(error.description, isError: true)
        }
        refresh()
    }

    /// 随机选活动区落点：与全部现有装饰保持约一个装饰宽（6%）以上间距，20 次未中则允许重叠。
    private static func randomXPercent(avoiding existing: [Double]) -> Double {
        for _ in 0..<20 {
            let candidate = Double.random(in: 0.04...0.96)
            if existing.allSatisfy({ abs($0 - candidate) >= 0.06 }) {
                return candidate
            }
        }
        return Double.random(in: 0.04...0.96)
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

    private func buySelectedAnimal() {
        guard let species = selectedSpecies, let tier = selectedTier else { return }
        // 栏位满时按钮显示“扩建栏位”，这里直接走扩建，避免玩家来回切页。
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
            // 按钮在"设为快捷 / 撤销"间切换
            if session.state.quickFoodID == item.id {
                clearQuickFood()
            } else {
                assignQuickFood(item: item)
            }
        case .medicine:
            treatAllSick(item: item)
        }
    }

    /// 随机投放：食物/药品落到牧场随机位置（位置由表现层随机），弹窗保持打开。
    private func dropItem(item: GameConfig.Item) {
        let result: Result<[GameEvent], GameError>
        switch item.kind {
        case .food:
            result = session.send(.dropFood(itemID: item.id))
        case .medicine:
            result = session.send(.dropMedicine(itemID: item.id))
        }
        switch result {
        case .success:
            setStatus("已在牧场随机投放 \(item.name)", isError: false)
        case let .failure(error):
            setStatus(error.description, isError: true)
        }
        refresh()
    }

    private func clearQuickFood() {
        switch session.send(.clearQuickFood) {
        case .success:
            setStatus("已撤销快捷食物", isError: false)
        case let .failure(error):
            setStatus(error.description, isError: true)
        }
        refresh()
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

// MARK: - 物种行（动物页列表）

private final class ShopSpeciesRowView: NSView {
    let species: GameConfig.Animal
    private let avatarView = NSImageView()
    private let nameLabel = UIBuild.label(font: .systemFont(ofSize: 11.5, weight: .semibold))
    private let priceLabel = UIBuild.label(font: .monospacedDigitSystemFont(ofSize: 10, weight: .medium),
                                           color: UIStyle.secondaryText,
                                           alignment: .right)
    var onSelect: ((GameConfig.Animal) -> Void)?
    var isSelected = false {
        didSet { updateBackground() }
    }

    init(species: GameConfig.Animal, onSelect: @escaping (GameConfig.Animal) -> Void) {
        self.species = species
        self.onSelect = onSelect
        super.init(frame: .zero)

        wantsLayer = true
        layer?.cornerRadius = 6

        avatarView.image = AnimalAvatar.image(speciesID: species.id, isAdult: true)
        avatarView.imageScaling = .scaleProportionallyUpOrDown
        nameLabel.stringValue = species.name
        priceLabel.stringValue = "¥\(UIFmt.coins(species.price))"

        for view in [avatarView, nameLabel, priceLabel] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 44),

            avatarView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 7),
            avatarView.centerYAnchor.constraint(equalTo: centerYAnchor),
            avatarView.widthAnchor.constraint(equalToConstant: 34),
            avatarView.heightAnchor.constraint(equalToConstant: 32),

            nameLabel.leadingAnchor.constraint(equalTo: avatarView.trailingAnchor, constant: 8),
            nameLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            nameLabel.trailingAnchor.constraint(lessThanOrEqualTo: priceLabel.leadingAnchor, constant: -6),

            priceLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            priceLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        updateBackground()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func refresh(session: GameSession) {
        priceLabel.stringValue = "¥\(UIFmt.coins(species.price))"
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        onSelect?(species)
    }

    private func updateBackground() {
        layer?.backgroundColor = (isSelected ? UIStyle.selectedRowBackground : UIStyle.rowBackground).cgColor
    }
}

// MARK: - 物品行

private final class ShopItemRowView: NSView {
    private let item: GameConfig.Item
    private let onQuickAction: (GameConfig.Item) -> Void
    private let onDrop: (GameConfig.Item) -> Void
    private let avatarView = NSImageView()
    private let titleLabel = UIBuild.label(font: .systemFont(ofSize: 11.5, weight: .semibold))
    private let detailLabel = UIBuild.label(font: .systemFont(ofSize: 9.5), color: UIStyle.secondaryText)
    private let quickButton = ActionButton(title: "设为快捷")
    private let dropButton = ActionButton(title: "随机投放")

    init(item: GameConfig.Item,
         onQuickAction: @escaping (GameConfig.Item) -> Void,
         onDrop: @escaping (GameConfig.Item) -> Void) {
        self.item = item
        self.onQuickAction = onQuickAction
        self.onDrop = onDrop
        super.init(frame: .zero)

        wantsLayer = true
        layer?.backgroundColor = UIStyle.rowBackground.cgColor
        layer?.cornerRadius = 6

        avatarView.image = NSImage(named: item.kind == .food ? "food_\(item.id)" : "medicine")
        avatarView.imageScaling = .scaleProportionallyUpOrDown
        titleLabel.stringValue = "\(item.name) · \(UIFmt.itemEffect(item))"

        for view in [avatarView, titleLabel, detailLabel, quickButton, dropButton] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        quickButton.handler = { [weak self] in
            guard let self = self else { return }
            self.onQuickAction(self.item)
        }
        dropButton.handler = { [weak self] in
            guard let self = self else { return }
            self.onDrop(self.item)
        }

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 46),

            avatarView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            avatarView.centerYAnchor.constraint(equalTo: centerYAnchor),
            avatarView.widthAnchor.constraint(equalToConstant: 32),
            avatarView.heightAnchor.constraint(equalToConstant: 32),

            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 7),
            titleLabel.leadingAnchor.constraint(equalTo: avatarView.trailingAnchor, constant: 8),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: quickButton.leadingAnchor, constant: -6),

            detailLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            detailLabel.leadingAnchor.constraint(equalTo: avatarView.trailingAnchor, constant: 8),
            detailLabel.trailingAnchor.constraint(lessThanOrEqualTo: quickButton.leadingAnchor, constant: -6),

            dropButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            dropButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            dropButton.widthAnchor.constraint(equalToConstant: 74),

            quickButton.trailingAnchor.constraint(equalTo: dropButton.leadingAnchor, constant: -4),
            quickButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            quickButton.widthAnchor.constraint(equalToConstant: 74),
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
        let canAfford = state.wallet >= item.price

        guard unlocked else {
            detailLabel.stringValue = "\(priceText) · 养成 \(item.unlockAdults) 只成年后解锁（当前 \(state.adultsRaised) 只）"
            quickButton.isHidden = true
            dropButton.isHidden = true
            return
        }

        let sickCount = session.state.animals.filter { session.engine.isSick($0) }.count
        detailLabel.stringValue = item.kind == .medicine ? "\(priceText) · 生病 \(sickCount) 只" : priceText
        quickButton.isHidden = false
        dropButton.isHidden = false
        dropButton.isEnabled = canAfford

        switch item.kind {
        case .food:
            quickButton.title = isQuick ? "撤销" : "设为快捷"
            quickButton.isEnabled = true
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
    private let avatarView = NSImageView()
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

        avatarView.image = NSImage(named: "facility_\(spec.id)")
        avatarView.imageScaling = .scaleProportionallyUpOrDown

        titleLabel.stringValue = spec.name
        for view in [avatarView, titleLabel, detailLabel, actionButton] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        actionButton.handler = { [weak self] in
            guard let self else { return }
            self.onTap(self.spec)
        }

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 46),

            avatarView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            avatarView.centerYAnchor.constraint(equalTo: centerYAnchor),
            avatarView.widthAnchor.constraint(equalToConstant: 32),
            avatarView.heightAnchor.constraint(equalToConstant: 32),

            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 7),
            titleLabel.leadingAnchor.constraint(equalTo: avatarView.trailingAnchor, constant: 8),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: actionButton.leadingAnchor, constant: -6),

            detailLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            detailLabel.leadingAnchor.constraint(equalTo: avatarView.trailingAnchor, constant: 8),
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
            return "派 \(spec.beeCount(level: level)) 只蜜蜂，各收 1 只满袋动物并捡 1 枚金币"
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
    private let onAdd: (GameConfig.Decoration) -> Void
    private let onRemove: (GameConfig.Decoration) -> Void
    private let avatarView = NSImageView()
    private let titleLabel = UIBuild.label(font: .systemFont(ofSize: 11.5, weight: .semibold))
    private let detailLabel = UIBuild.label(font: .systemFont(ofSize: 9.5), color: UIStyle.secondaryText)
    private let placeButton = ActionButton(title: "摆放 +1")
    private let removeButton = ActionButton(title: "回收 -1")

    init(spec: GameConfig.Decoration,
         onAdd: @escaping (GameConfig.Decoration) -> Void,
         onRemove: @escaping (GameConfig.Decoration) -> Void) {
        self.spec = spec
        self.onAdd = onAdd
        self.onRemove = onRemove
        super.init(frame: .zero)

        wantsLayer = true
        layer?.backgroundColor = UIStyle.rowBackground.cgColor
        layer?.cornerRadius = 6

        avatarView.image = NSImage(named: "decor_\(spec.id)")
        avatarView.imageScaling = .scaleProportionallyUpOrDown
        titleLabel.stringValue = spec.name
        for view in [avatarView, titleLabel, detailLabel, placeButton, removeButton] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        placeButton.handler = { [weak self] in
            guard let self else { return }
            self.onAdd(self.spec)
        }
        removeButton.handler = { [weak self] in
            guard let self else { return }
            self.onRemove(self.spec)
        }

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 46),

            avatarView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            avatarView.centerYAnchor.constraint(equalTo: centerYAnchor),
            avatarView.widthAnchor.constraint(equalToConstant: 32),
            avatarView.heightAnchor.constraint(equalToConstant: 32),

            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 7),
            titleLabel.leadingAnchor.constraint(equalTo: avatarView.trailingAnchor, constant: 8),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: placeButton.leadingAnchor, constant: -6),

            detailLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            detailLabel.leadingAnchor.constraint(equalTo: avatarView.trailingAnchor, constant: 8),
            detailLabel.trailingAnchor.constraint(lessThanOrEqualTo: placeButton.leadingAnchor, constant: -6),

            removeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            removeButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            removeButton.widthAnchor.constraint(equalToConstant: 62),

            placeButton.trailingAnchor.constraint(equalTo: removeButton.leadingAnchor, constant: -4),
            placeButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            placeButton.widthAnchor.constraint(equalToConstant: 62),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func refresh(session: GameSession) {
        let owned = session.state.decorations.filter { $0.itemID == spec.id }.count
        let refund = Int((Double(spec.price) * session.config.decorations.refundPercent / 100).rounded())
        detailLabel.stringValue = "价格 \(UIFmt.coins(spec.price)) · 已摆放 \(owned) · 回收每件返 \(UIFmt.coins(refund))"
        placeButton.isEnabled = session.state.wallet >= spec.price
        removeButton.isEnabled = owned > 0
    }
}
