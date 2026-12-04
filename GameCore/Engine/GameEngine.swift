import Foundation

/// 游戏规则的唯一入口：状态只能经由 `apply` / `tick` 修改。
/// GameCore 不自己取时间与随机数，两者都由调用方注入；具体规则按系统分在 `Systems/`。
public final class GameEngine {
    /// 旧存档栏位上限高于当前配置时，自动放归超出的动物并记录，供 App 层提示
    public struct SlotLimitAdjustment: Equatable {
        public let releasedAnimalIDs: [AnimalID]
        public let refundedCoins: Int
    }

    public private(set) var config: GameConfig
    public private(set) var state: GameState
    /// 载入时因栏位上限下调而自动放归的记录；无调整时为 nil
    public private(set) var slotLimitAdjustment: SlotLimitAdjustment?
    private let random: RandomSource

    public init(config: GameConfig, state: GameState, random: RandomSource) {
        self.config = config
        self.state = state
        self.random = random
        normalizeSlotLimit()
    }

    /// 存档可能来自栏位上限更高的版本：夹到当前上限，多出的动物从尾部自动放归（保留最早获得的 N 只），
    /// 返还 50% 计价 + 动物钱袋，并解除食物分配，避免存档里出现"超编"状态。
    private func normalizeSlotLimit() {
        let limit = config.maxSlots
        guard state.unlockedSlots > limit || state.animals.count > limit else { return }
        state.unlockedSlots = min(state.unlockedSlots, limit)
        guard state.animals.count > limit else { return }

        var released: [AnimalID] = []
        var refunded = 0
        while state.animals.count > limit, let animal = state.animals.popLast() {
            released.append(animal.id)
            refunded += releaseRefund(for: animal) + animal.storedCoins
            for itemIndex in state.groundItems.indices {
                if case let .food(itemID, assignedTo, _) = state.groundItems[itemIndex].kind,
                   assignedTo == animal.id {
                    state.groundItems[itemIndex].kind = .food(itemID: itemID, assignedTo: nil, eatAt: nil)
                }
            }
        }
        state.wallet += refunded
        slotLimitAdjustment = SlotLimitAdjustment(releasedAnimalIDs: Array(released.reversed()),
                                                  refundedCoins: refunded)
    }

    // MARK: - 命令

    public func apply(_ command: GameCommand, now: Date) -> Result<[GameEvent], GameError> {
        switch command {
        case let .buyAnimal(speciesID, quality):
            return buyAnimal(speciesID: speciesID, quality: quality)
        case let .release(animalID):
            return release(animalID: animalID)
        case .buySlot:
            return buySlot()
        case let .setQuickFood(itemID):
            return setQuickFood(itemID: itemID)
        case .clearQuickFood:
            return clearQuickFood()
        case let .tapAnimal(animalID):
            return tapAnimal(animalID, now: now)
        case let .dropFood(itemID):
            return dropFood(itemID: itemID, now: now)
        case let .dropMedicine(itemID):
            return dropMedicine(itemID: itemID, now: now)
        case let .useMedicine(animalID, itemID):
            return CareSystem.useMedicine(config: config, state: &state, animalID: animalID, itemID: itemID)
        case let .treatAllSick(itemID):
            return CareSystem.treatAllSick(config: config, state: &state, itemID: itemID)
        case let .pickUp(itemID):
            return pickUp(itemID: itemID)
        case let .dragStep(animalID):
            return ProductionSystem.dragStep(config: config, state: &state, animalID: animalID, now: now)
        case let .buyFacility(facilityID):
            return FacilitySystem.purchase(config: config, state: &state, facilityID: facilityID, now: now)
        case let .upgradeFacility(facilityID):
            return FacilitySystem.upgrade(config: config, state: &state, facilityID: facilityID, now: now)
        case let .buyDecoration(itemID, xPercent):
            return buyDecoration(itemID: itemID, xPercent: xPercent)
        case let .removeDecoration(itemID):
            return removeDecoration(itemID: itemID)
        case let .moveDecoration(id, xPercent):
            return moveDecoration(id: id, xPercent: xPercent)
        }
    }

    // MARK: - 逻辑 tick（1s 驱动；离线结算走 OfflineSimulator）

    public func tick(now: Date) -> [GameEvent] {
        let dt = now.timeIntervalSince(state.lastTickAt)
        guard dt > 0 else {
            if now > state.lastTickAt { state.lastTickAt = now }
            return []
        }
        state.lastTickAt = now

        var events: [GameEvent] = []
        events += FeedingSystem.eatDueFood(config: config, state: &state, now: now)
        events += CareSystem.takeDueMedicine(config: config, state: &state, now: now)
        events += GrowthSystem.tick(config: config, state: &state, dt: dt)
        events += CareSystem.tick(config: config, state: &state, dt: dt, now: now, random: random)
        events += ProductionSystem.tick(config: config, state: &state, dt: dt, now: now)
        events += FacilitySystem.tick(config: config, state: &state, now: now, random: random)
        events += FeedingSystem.assignUnassignedFood(config: config, state: &state, now: now)
        events += CareSystem.assignUnassignedMedicine(config: config, state: &state, now: now)
        return events
    }

    // MARK: - 离线结算

    /// 间隔超过配置阈值才按离线处理；调用方负责在启动/唤醒时调用。
    public func settleOffline(now: Date) -> [GameEvent] {
        let gap = now.timeIntervalSince(state.lastTickAt)
        guard gap > config.offline.afterSeconds else { return [] }

        let unlockedBefore = unlockedItemIDs(upTo: state.adultsRaised)
        let result = OfflineSimulator.settle(config: config, state: state, now: now)
        state = result.state

        var events: [GameEvent] = [.offlineSettled(result.summary)]
        if unlockedItemIDs(upTo: state.adultsRaised) != unlockedBefore {
            events.append(.unlocksChanged)
        }
        return events
    }

    // MARK: - 查询（供 Render / UI 只读使用）

    public func animal(id: AnimalID) -> AnimalState? {
        state.animals.first { $0.id == id }
    }

    public func species(of animal: AnimalState) -> GameConfig.Animal? {
        config.animal(id: animal.speciesID)
    }

    public func isAdult(_ animal: AnimalState) -> Bool {
        GrowthSystem.isAdult(config: config, animal: animal)
    }

    public func isSick(_ animal: AnimalState) -> Bool {
        CareSystem.isSick(config: config, animal: animal)
    }

    public func isProducing(_ animal: AnimalState) -> Bool {
        ProductionSystem.isProducing(config: config, animal: animal)
    }

    public var availableAnimals: [GameConfig.Animal] {
        config.enabledAnimals
    }

    public func price(speciesID: String, quality: Quality) -> Int? {
        guard let species = config.animal(id: speciesID) else { return nil }
        let multiplier = pow(config.quality.priceBase, Double(quality.stars - 1))
        return Int((Double(species.price) * multiplier).rounded())
    }

    public func releaseRefund(for animal: AnimalState) -> Int {
        guard let price = price(speciesID: animal.speciesID, quality: animal.quality) else { return 0 }
        return Int((Double(price) * config.release.refundPercent / 100).rounded())
    }

    public var nextSlotPrice: Int? {
        SlotSystem.nextSlotPrice(config: config, state: state)
    }

    public func isItemUnlocked(_ item: GameConfig.Item) -> Bool {
        UnlockSystem.isItemUnlocked(item, state: state)
    }

    public func unlockedItemIDs(upTo adultsRaised: Int) -> [String] {
        UnlockSystem.unlockedItemIDs(config: config, adultsRaised: adultsRaised)
    }

    /// 设施当前等级（未购买返回 nil）
    public func facilityLevel(_ facilityID: String) -> Int? {
        state.facilities[facilityID]?.level
    }

    public func facilityUpgradePrice(_ facilityID: String) -> Int? {
        guard let spec = config.facility(id: facilityID),
              let level = state.facilities[facilityID]?.level else { return nil }
        return FacilitySystem.upgradePrice(config: config, spec: spec, currentLevel: level)
    }

    public func bagCapacity(for animal: AnimalState) -> Int {
        ProductionSystem.bagCapacity(config: config, animal: animal)
    }

    public func coinPerPayout(for animal: AnimalState) -> Double {
        ProductionSystem.coinPerPayout(config: config, animal: animal)
    }

    /// 动物名下的便便数量（详情面板与调试用）
    public func poopCount(for animalID: AnimalID) -> Int {
        state.groundItems.reduce(0) { count, item in
            if case let .poop(owner) = item.kind, owner == animalID { return count + 1 }
            return count
        }
    }

    // MARK: - 实现：购买 / 栏位 / 放归

    private func buyAnimal(speciesID: String, quality: Quality) -> Result<[GameEvent], GameError> {
        guard let species = config.animal(id: speciesID), species.enabled else {
            return .failure(.unknownSpecies(speciesID))
        }
        guard let tier = config.tier(for: quality), tier.purchasable else {
            return .failure(.qualityNotPurchasable(quality))
        }
        guard state.animals.count < state.unlockedSlots else {
            return .failure(.slotsFull)
        }
        guard let price = price(speciesID: speciesID, quality: quality) else {
            return .failure(.unknownSpecies(speciesID))
        }
        guard state.wallet >= price else {
            return .failure(.notEnoughCoins(required: price, current: state.wallet))
        }

        state.wallet -= price
        let id = AnimalID(state.nextEntityID)
        state.nextEntityID += 1

        let name = config.names[random.nextInt(in: 0..<config.names.count)]
        let animal = AnimalState(id: id,
                                 speciesID: species.id,
                                 quality: quality,
                                 name: name,
                                 fullness: config.fullness.initial,
                                 poopCountdown: CareSystem.randomPoopInterval(species: species, random: random))
        state.animals.append(animal)
        return .success([.walletChanged, .animalAdded(id)])
    }

    private func release(animalID: AnimalID) -> Result<[GameEvent], GameError> {
        guard let index = state.animals.firstIndex(where: { $0.id == animalID }) else {
            return .failure(.unknownAnimal(animalID))
        }
        let animal = state.animals.remove(at: index)
        state.wallet += releaseRefund(for: animal) + animal.storedCoins

        for itemIndex in state.groundItems.indices {
            if case let .food(itemID, assignedTo, _) = state.groundItems[itemIndex].kind,
               assignedTo == animalID {
                state.groundItems[itemIndex].kind = .food(itemID: itemID, assignedTo: nil, eatAt: nil)
            }
        }

        return .success([.walletChanged, .animalRemoved(animalID)])
    }

    private func buySlot() -> Result<[GameEvent], GameError> {
        guard let price = nextSlotPrice else {
            return .failure(.maxSlotsReached)
        }
        guard state.wallet >= price else {
            return .failure(.notEnoughCoins(required: price, current: state.wallet))
        }
        state.wallet -= price
        state.unlockedSlots += 1
        return .success([.walletChanged])
    }

    private func buyDecoration(itemID: String, xPercent: Double) -> Result<[GameEvent], GameError> {
        guard let decoration = config.decoration(id: itemID) else {
            return .failure(.unknownDecoration(itemID))
        }
        guard state.wallet >= decoration.price else {
            return .failure(.notEnoughCoins(required: decoration.price, current: state.wallet))
        }

        state.wallet -= decoration.price
        let id = DecorationID(state.nextEntityID)
        state.nextEntityID += 1
        state.decorations.append(DecorationState(id: id,
                                                  itemID: itemID,
                                                  xPercent: min(max(xPercent, 0), 1)))
        return .success([.walletChanged, .decorationAdded(id)])
    }

    private func removeDecoration(itemID: String) -> Result<[GameEvent], GameError> {
        guard let decoration = config.decoration(id: itemID) else {
            return .failure(.unknownDecoration(itemID))
        }
        guard let index = state.decorations.lastIndex(where: { $0.itemID == itemID }) else {
            return .failure(.decorationNotOwned(itemID))
        }

        let removed = state.decorations.remove(at: index)
        let refund = Int((Double(decoration.price) * config.decorations.refundPercent / 100).rounded())
        state.wallet += refund
        return .success([.walletChanged, .decorationRemoved(removed.id)])
    }

    private func moveDecoration(id: DecorationID, xPercent: Double) -> Result<[GameEvent], GameError> {
        guard let index = state.decorations.firstIndex(where: { $0.id == id }) else {
            return .failure(.decorationNotFound(id))
        }
        state.decorations[index].xPercent = min(max(xPercent, 0), 1)
        return .success([])
    }

    private func setQuickFood(itemID: String) -> Result<[GameEvent], GameError> {
        guard let item = config.item(id: itemID) else {
            return .failure(.unknownItem(itemID))
        }
        guard item.kind == .food else {
            return .failure(.itemNotFood(itemID))
        }
        guard item.enabled, isItemUnlocked(item) else {
            return .failure(.itemNotUnlocked(itemID))
        }
        state.quickFoodID = itemID
        return .success([])
    }

    private func clearQuickFood() -> Result<[GameEvent], GameError> {
        state.quickFoodID = ""
        return .success([])
    }

    // MARK: - 实现：投喂 / 拾取 / 抚摸

    private func tapAnimal(_ animalID: AnimalID, now: Date) -> Result<[GameEvent], GameError> {
        guard let index = state.animals.firstIndex(where: { $0.id == animalID }) else {
            return .failure(.unknownAnimal(animalID))
        }
        var events: [GameEvent] = []

        let collected = state.animals[index].storedCoins
        if collected > 0 {
            state.animals[index].storedCoins = 0
            state.wallet += collected
            state.lifetimeEarned += collected
            events.append(.walletChanged)
        }

        state.animals[index].petBuffUntil = now.addingTimeInterval(config.coins.petSeconds)
        events.append(.animalPetted(animalID))
        return .success(events)
    }

    private func dropFood(itemID: String, now: Date) -> Result<[GameEvent], GameError> {
        guard let item = config.item(id: itemID) else {
            return .failure(.unknownItem(itemID))
        }
        guard item.kind == .food else {
            return .failure(.itemNotFood(itemID))
        }
        guard item.enabled, isItemUnlocked(item) else {
            return .failure(.itemNotUnlocked(itemID))
        }
        guard state.wallet >= item.price else {
            return .failure(.notEnoughCoins(required: item.price, current: state.wallet))
        }
        guard FeedingSystem.foodCount(in: state) < config.food.groundMax else {
            return .failure(.foodGroundFull)
        }

        state.wallet -= item.price
        let id = GroundItemID(state.nextEntityID)
        state.nextEntityID += 1
        state.groundItems.append(GroundItem(id: id,
                                            kind: .food(itemID: itemID, assignedTo: nil, eatAt: nil),
                                            spawnedAt: now))

        var events: [GameEvent] = [.walletChanged, .groundItemSpawned(id)]
        events += FeedingSystem.assignUnassignedFood(config: config, state: &state, now: now)
        return .success(events)
    }

    /// 商店"随机投放"：药品落到地面（位置由表现层随机，存档不记位置），
    /// 生病动物自动认领并在到点时吃掉恢复健康；无人生病则留在地面等下轮。
    private func dropMedicine(itemID: String, now: Date) -> Result<[GameEvent], GameError> {
        guard let item = config.item(id: itemID) else {
            return .failure(.unknownItem(itemID))
        }
        guard item.kind == .medicine else {
            return .failure(.itemNotMedicine(itemID))
        }
        guard item.enabled, isItemUnlocked(item) else {
            return .failure(.itemNotUnlocked(itemID))
        }
        guard state.wallet >= item.price else {
            return .failure(.notEnoughCoins(required: item.price, current: state.wallet))
        }
        guard FeedingSystem.foodCount(in: state) < config.food.groundMax else {
            return .failure(.foodGroundFull)
        }

        state.wallet -= item.price
        let id = GroundItemID(state.nextEntityID)
        state.nextEntityID += 1
        state.groundItems.append(GroundItem(id: id,
                                            kind: .medicine(itemID: itemID, assignedTo: nil, takeAt: nil),
                                            spawnedAt: now))

        var events: [GameEvent] = [.walletChanged, .groundItemSpawned(id)]
        events += CareSystem.assignUnassignedMedicine(config: config, state: &state, now: now)
        return .success(events)
    }

    private func pickUp(itemID: GroundItemID) -> Result<[GameEvent], GameError> {
        guard let index = state.groundItems.firstIndex(where: { $0.id == itemID }) else {
            return .failure(.groundItemNotFound(itemID))
        }

        switch state.groundItems[index].kind {
        case let .coin(value):
            state.groundItems.remove(at: index)
            state.wallet += value
            state.lifetimeEarned += value
            return .success([.walletChanged, .groundItemRemoved(itemID)])

        case .poop:
            return CareSystem.cleanPoop(config: config, state: &state, itemID: itemID)

        case .food, .medicine:
            return .failure(.groundItemNotCollectable(itemID))
        }
    }

    #if DEBUG
    /// 调试菜单用；Release 构建不编译。
    public func replaceConfig(_ newConfig: GameConfig) {
        config = newConfig
    }

    public func debugAddCoins(_ amount: Int) {
        state.wallet += amount
        state.lifetimeEarned += max(0, amount)
    }

    public func debugSimulateOffline(hours: Double, now: Date) -> [GameEvent] {
        state.lastTickAt = now.addingTimeInterval(-hours * 3600)
        return settleOffline(now: now)
    }
    #endif
}
