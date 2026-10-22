import Foundation

/// 游戏规则的唯一入口：状态只能经由 `apply` / `tick` 修改。
/// GameCore 不自己取时间与随机数，两者都由调用方注入。
public final class GameEngine {
    public private(set) var config: GameConfig
    public private(set) var state: GameState
    private let random: RandomSource

    public init(config: GameConfig, state: GameState, random: RandomSource) {
        self.config = config
        self.state = state
        self.random = random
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
        case let .tapAnimal(animalID):
            return tapAnimal(animalID, now: now)
        case let .dropFood(itemID):
            return dropFood(itemID: itemID, now: now)
        case let .pickUp(itemID):
            return pickUp(itemID: itemID)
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
        events += processFood(now: now)
        events += updateGrowthAndFullness(dt: dt)
        events += processProduction(dt: dt, now: now)
        events += assignFoodIfNeeded(now: now)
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
        guard let species = species(of: animal) else { return false }
        return animal.grownSeconds >= species.growthSeconds
    }

    public func isSick(_ animal: AnimalState) -> Bool {
        animal.health < config.health.sickBelow
    }

    public func isProducing(_ animal: AnimalState) -> Bool {
        animal.health >= config.health.stopBelow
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
        guard state.unlockedSlots < config.maxSlots else { return nil }
        let index = state.unlockedSlots - config.slots.initial
        guard config.slots.upgradePrices.indices.contains(index) else { return nil }
        return config.slots.upgradePrices[index]
    }

    public func isItemUnlocked(_ item: GameConfig.Item) -> Bool {
        state.adultsRaised >= item.unlockAdults
    }

    public func unlockedItemIDs(upTo adultsRaised: Int) -> [String] {
        config.items.filter { $0.enabled && adultsRaised >= $0.unlockAdults }.map(\.id)
    }

    /// 钱袋容量 = 单次产币 × 存币次数 × 品质倍率（宠物/生病倍率不改变容量）
    public func bagCapacity(for animal: AnimalState) -> Int {
        guard let species = species(of: animal),
              let tier = config.tier(for: animal.quality) else { return 0 }
        return Int((Double(species.coinAmount) * Double(species.bagPayouts) * tier.coinMultiplier).rounded())
    }

    /// 单次基础产币（含幼崽/生病倍率，不含抚摸加成）
    public func coinPerPayout(for animal: AnimalState) -> Double {
        guard let species = species(of: animal),
              let tier = config.tier(for: animal.quality) else { return 0 }
        var amount = Double(species.coinAmount) * tier.coinMultiplier
        if !isAdult(animal) { amount *= config.coins.babyMultiplier }
        if isSick(animal) { amount *= config.coins.sickMultiplier }
        return amount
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
        let interval = species.poopIntervalSeconds
        let poopCountdown = interval.lowerBound
            + (interval.upperBound - interval.lowerBound) * random.nextDouble()
        let animal = AnimalState(id: id,
                                 speciesID: species.id,
                                 quality: quality,
                                 name: name,
                                 fullness: config.fullness.initial,
                                 poopCountdown: poopCountdown)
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
        guard foodCount() < config.food.groundMax else {
            return .failure(.foodGroundFull)
        }

        state.wallet -= item.price
        let id = GroundItemID(state.nextEntityID)
        state.nextEntityID += 1
        state.groundItems.append(GroundItem(id: id,
                                            kind: .food(itemID: itemID, assignedTo: nil, eatAt: nil),
                                            spawnedAt: now))

        var events: [GameEvent] = [.walletChanged, .groundItemSpawned(id)]
        events += assignFoodIfNeeded(now: now)
        return .success(events)
    }

    private func pickUp(itemID: GroundItemID) -> Result<[GameEvent], GameError> {
        guard let index = state.groundItems.firstIndex(where: { $0.id == itemID }) else {
            return .failure(.groundItemNotFound(itemID))
        }
        guard case let .coin(value) = state.groundItems[index].kind else {
            return .failure(.groundItemNotCollectable(itemID))
        }

        state.groundItems.remove(at: index)
        state.wallet += value
        state.lifetimeEarned += value
        return .success([.walletChanged, .groundItemRemoved(itemID)])
    }

    // MARK: - 实现：tick 内部系统

    private func updateGrowthAndFullness(dt: Double) -> [GameEvent] {
        var events: [GameEvent] = []
        let adultsBefore = state.adultsRaised

        for index in state.animals.indices {
            var animal = state.animals[index]
            guard let species = config.animal(id: animal.speciesID) else { continue }

            let wasAdult = animal.grownSeconds >= species.growthSeconds
            if !wasAdult, animal.fullness > 0, animal.health >= config.health.sickBelow {
                let multiplier = animal.fullness >= config.fullness.wellFedAtLeast
                    ? config.fullness.wellFedGrowthMultiplier
                    : 1
                animal.grownSeconds = min(animal.grownSeconds + dt * multiplier, species.growthSeconds)
                if animal.grownSeconds >= species.growthSeconds {
                    events.append(.animalGrewUp(animal.id))
                    state.adultsRaised += 1
                }
            }

            animal.fullness = max(0, animal.fullness - config.fullness.decayPerSecond * dt)
            state.animals[index] = animal
        }

        if state.adultsRaised > adultsBefore,
           unlockedItemIDs(upTo: state.adultsRaised) != unlockedItemIDs(upTo: adultsBefore) {
            events.append(.unlocksChanged)
        }
        return events
    }

    /// 食物到点就吃掉；吃到时间在分配时就定好，不等表现层回报（见 ARCHITECTURE 5.3）。
    private func processFood(now: Date) -> [GameEvent] {
        var events: [GameEvent] = []
        var indicesToRemove: [Int] = []

        for index in state.groundItems.indices {
            guard case let .food(itemID, assignedTo, eatAt) = state.groundItems[index].kind,
                  let animalID = assignedTo else { continue }
            guard let eatAt, eatAt <= now else { continue }

            guard let animalIndex = state.animals.firstIndex(where: { $0.id == animalID }),
                  let item = config.item(id: itemID) else {
                state.groundItems[index].kind = .food(itemID: itemID, assignedTo: nil, eatAt: nil)
                continue
            }

            state.animals[animalIndex].fullness = min(100, state.animals[animalIndex].fullness + (item.fullness ?? 0))
            events.append(.foodEaten(state.groundItems[index].id, by: animalID))
            events.append(.animalStatusChanged(animalID))
            indicesToRemove.append(index)
        }

        for index in indicesToRemove.sorted(by: >) {
            let id = state.groundItems[index].id
            state.groundItems.remove(at: index)
            events.append(.groundItemRemoved(id))
        }
        return events
    }

    /// 把没人要的食物分配给"饱腹最低、< seekFoodBelow 且尚未被分配"的动物。
    private func assignFoodIfNeeded(now: Date) -> [GameEvent] {
        var events: [GameEvent] = []
        var assignedAnimals = Set<AnimalID>()
        for item in state.groundItems {
            if case let .food(_, assignedTo, _) = item.kind, let assignedTo {
                assignedAnimals.insert(assignedTo)
            }
        }

        for index in state.groundItems.indices {
            guard case let .food(itemID, assignedTo, _) = state.groundItems[index].kind,
                  assignedTo == nil else { continue }
            guard let candidate = state.animals
                .filter({ $0.fullness < config.fullness.seekFoodBelow && !assignedAnimals.contains($0.id) })
                .min(by: { $0.fullness < $1.fullness }) else { break }

            let eatAt = now.addingTimeInterval(config.food.eatDelaySeconds)
            state.groundItems[index].kind = .food(itemID: itemID, assignedTo: candidate.id, eatAt: eatAt)
            assignedAnimals.insert(candidate.id)
            events.append(.foodAssigned(state.groundItems[index].id, to: candidate.id))
        }
        return events
    }

    private func processProduction(dt: Double, now: Date) -> [GameEvent] {
        var events: [GameEvent] = []

        for index in state.animals.indices {
            var animal = state.animals[index]
            guard let species = config.animal(id: animal.speciesID),
                  isProducing(animal),
                  species.coinEverySeconds > 0 else { continue }

            animal.coinProgress += dt
            let interval = species.coinEverySeconds
            while animal.coinProgress >= interval {
                animal.coinProgress -= interval

                var amount = coinPerPayout(for: animal)
                if let until = animal.petBuffUntil, now < until {
                    amount *= config.coins.petMultiplier
                }
                amount += animal.coinRemainder
                let payout = Int(amount.rounded(.down))
                animal.coinRemainder = amount - Double(payout)
                guard payout > 0 else { continue }

                let space = max(0, bagCapacity(for: animal) - animal.storedCoins)
                let toBag = min(payout, space)
                animal.storedCoins += toBag
                let overflow = payout - toBag
                if overflow > 0 {
                    events += spawnCoin(value: overflow, at: now)
                }
                events.append(.animalStatusChanged(animal.id))
            }
            state.animals[index] = animal
        }
        return events
    }

    /// 地面金币到上限时把最早一枚自动入账（不丢钱），再放新币。
    private func spawnCoin(value: Int, at now: Date) -> [GameEvent] {
        guard value > 0 else { return [] }
        var events: [GameEvent] = []

        if config.coins.groundMax <= 0 {
            state.wallet += value
            state.lifetimeEarned += value
            return [.walletChanged]
        }

        if coinCount() >= config.coins.groundMax,
           let oldestIndex = state.groundItems.firstIndex(where: { item in
               if case .coin = item.kind { return true }
               return false
           }),
           case let .coin(oldValue) = state.groundItems[oldestIndex].kind {
            let removedID = state.groundItems[oldestIndex].id
            state.groundItems.remove(at: oldestIndex)
            state.wallet += oldValue
            state.lifetimeEarned += oldValue
            events.append(.walletChanged)
            events.append(.groundItemRemoved(removedID))
        }

        let id = GroundItemID(state.nextEntityID)
        state.nextEntityID += 1
        state.groundItems.append(GroundItem(id: id, kind: .coin(value: value), spawnedAt: now))
        events.append(.groundItemSpawned(id))
        return events
    }

    private func foodCount() -> Int {
        state.groundItems.reduce(0) { count, item in
            if case .food = item.kind { return count + 1 }
            return count
        }
    }

    private func coinCount() -> Int {
        state.groundItems.reduce(0) { count, item in
            if case .coin = item.kind { return count + 1 }
            return count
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
