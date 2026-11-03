import Foundation

/// 设施三件套（GDD 3.8）：金钱蜂巢、魔法扫帚、布谷屋。
/// 每种只能有一个，按等级周期性自动生效；不占栏位、动物可从设施前走过。
public enum FacilitySystem {
    // MARK: - 购买 / 升级

    public static func purchase(config: GameConfig,
                                state: inout GameState,
                                facilityID: String,
                                now: Date) -> Result<[GameEvent], GameError> {
        guard let spec = config.facility(id: facilityID) else {
            return .failure(.unknownFacility(facilityID))
        }
        guard state.facilities[facilityID] == nil else {
            return .failure(.facilityAlreadyOwned(facilityID))
        }
        guard state.wallet >= spec.price else {
            return .failure(.notEnoughCoins(required: spec.price, current: state.wallet))
        }

        state.wallet -= spec.price
        state.facilities[facilityID] = FacilityState(level: 1,
                                                     nextActionAt: now.addingTimeInterval(interval(spec, level: 1)))
        return .success([.walletChanged, .facilityChanged(facilityID)])
    }

    public static func upgrade(config: GameConfig,
                               state: inout GameState,
                               facilityID: String,
                               now: Date) -> Result<[GameEvent], GameError> {
        guard let spec = config.facility(id: facilityID) else {
            return .failure(.unknownFacility(facilityID))
        }
        guard let current = state.facilities[facilityID] else {
            return .failure(.facilityNotOwned(facilityID))
        }
        guard let price = upgradePrice(config: config, spec: spec, currentLevel: current.level) else {
            return .failure(.facilityMaxLevel(facilityID))
        }
        guard state.wallet >= price else {
            return .failure(.notEnoughCoins(required: price, current: state.wallet))
        }

        let newLevel = current.level + 1
        state.wallet -= price
        state.facilities[facilityID] = FacilityState(level: newLevel,
                                                     nextActionAt: now.addingTimeInterval(interval(spec, level: newLevel)))
        return .success([.walletChanged, .facilityChanged(facilityID)])
    }

    /// 升级价 = 购买价 × upgradePriceMultiplier^当前等级；已满级返回 nil
    public static func upgradePrice(config: GameConfig,
                                    spec: GameConfig.Facilities.Facility,
                                    currentLevel: Int) -> Int? {
        guard currentLevel < maxLevel(spec) else { return nil }
        let price = Double(spec.price) * pow(config.facilities.upgradePriceMultiplier, Double(currentLevel))
        return Int(price.rounded())
    }

    public static func maxLevel(_ spec: GameConfig.Facilities.Facility) -> Int {
        spec.maxLevel ?? spec.intervalSeconds.count
    }

    public static func interval(_ spec: GameConfig.Facilities.Facility, level: Int) -> Double {
        guard !spec.intervalSeconds.isEmpty else { return 60 }
        let index = min(max(level - 1, 0), spec.intervalSeconds.count - 1)
        return spec.intervalSeconds[index]
    }

    // MARK: - 自动生效

    /// 由 1s tick 驱动；离线结算不跑设施（离线收益按 GDD D3 统一折算）。
    public static func tick(config: GameConfig,
                            state: inout GameState,
                            now: Date,
                            random: RandomSource) -> [GameEvent] {
        var events: [GameEvent] = []
        // 按 id 排序保证确定性
        for facilityID in state.facilities.keys.sorted() {
            guard let spec = config.facility(id: facilityID),
                  var facility = state.facilities[facilityID] else { continue }

            let level = facility.level
            guard let due = facility.nextActionAt else {
                facility.nextActionAt = now.addingTimeInterval(interval(spec, level: level))
                state.facilities[facilityID] = facility
                continue
            }
            guard now >= due else { continue }

            let step = interval(spec, level: level)
            var guardCount = 0
            var nextDue = due
            while nextDue <= now && guardCount < 8 {
                events += perform(config: config, state: &state, spec: spec, level: level, now: now, random: random)
                nextDue = nextDue.addingTimeInterval(max(step, 1))
                guardCount += 1
            }
            facility.nextActionAt = max(nextDue, now)
            state.facilities[facilityID] = facility
        }
        return events
    }

    private static func perform(config: GameConfig,
                                state: inout GameState,
                                spec: GameConfig.Facilities.Facility,
                                level: Int,
                                now: Date,
                                random: RandomSource) -> [GameEvent] {
        switch spec.id {
        case "beehive":
            let bees = spec.beeCount(level: level)
            var collected = collectFullBags(config: config, state: &state, limit: bees)
            collected += collectGroundCoins(config: config,
                                            state: &state,
                                            limit: bees,
                                            now: now)
            return collected
        case "broom": return sweepOnePoop(config: config, state: &state)
        case "cuckoo": return feedHungry(config: config,
                                         state: &state,
                                         spec: spec,
                                         level: level,
                                         now: now,
                                         random: random)
        default: return []
        }
    }

    /// 金钱蜂巢：每只蜜蜂收一只"钱袋已满"的动物，一次最多 `limit` 只（按动物顺序，保证确定性）
    private static func collectFullBags(config: GameConfig,
                                       state: inout GameState,
                                       limit: Int) -> [GameEvent] {
        guard limit > 0 else { return [] }
        var events: [GameEvent] = []
        var collected = 0
        for index in state.animals.indices {
            guard collected < limit else { break }
            let capacity = ProductionSystem.bagCapacity(config: config, animal: state.animals[index])
            guard capacity > 0, state.animals[index].storedCoins >= capacity else { continue }
            let amount = state.animals[index].storedCoins
            state.animals[index].storedCoins = 0
            state.wallet += amount
            state.lifetimeEarned += amount
            events.append(.walletChanged)
            events.append(.animalStatusChanged(state.animals[index].id))
            collected += 1
        }
        return events
    }

    /// 蜜蜂捡钱：每次最多捡起 `limit` 枚地面金币（从最早的一枚开始），收益直接入账
    static func collectGroundCoins(config: GameConfig,
                                   state: inout GameState,
                                   limit: Int,
                                   now: Date) -> [GameEvent] {
        guard limit > 0 else { return [] }
        var events: [GameEvent] = []
        var collected = 0

        while collected < limit,
              let index = state.groundItems.firstIndex(where: { item in
                  if case .coin = item.kind { return true }
                  return false
              }),
              case let .coin(value) = state.groundItems[index].kind {
            let id = state.groundItems[index].id
            state.groundItems.remove(at: index)
            state.wallet += value
            state.lifetimeEarned += value
            events.append(.groundItemRemoved(id))
            collected += 1
        }

        if collected > 0 {
            events.insert(.walletChanged, at: 0)
        }
        return events
    }

    /// 魔法扫帚：清掉最老的一坨便便，清理奖励照给
    private static func sweepOnePoop(config: GameConfig, state: inout GameState) -> [GameEvent] {
        guard let index = state.groundItems.firstIndex(where: { item in
            if case .poop = item.kind { return true }
            return false
        }) else { return [] }

        let id = state.groundItems[index].id
        state.groundItems.remove(at: index)
        state.wallet += config.health.poopCleanReward
        state.lifetimeEarned += config.health.poopCleanReward
        return [.walletChanged, .groundItemRemoved(id)]
    }

    /// 布谷屋：发现有饱腹低于阈值的动物时，给每种已解锁食物各撒 1~feedPerFoodMax(等级) 个在地上
    /// （自动扣钱；某个种类买不起就跳过，不因最贵的买不起而整体罢工；地面食物总量不超过 groundMax）
    private static func feedHungry(config: GameConfig,
                                   state: inout GameState,
                                   spec: GameConfig.Facilities.Facility,
                                   level: Int,
                                   now: Date,
                                   random: RandomSource) -> [GameEvent] {
        let threshold = spec.feedBelow ?? 50
        guard state.animals.contains(where: { $0.fullness < threshold }) else { return [] }

        let cap = spec.feedPerFoodMax(level: level)
        let foods = config.items.filter {
            $0.kind == .food && $0.enabled && UnlockSystem.isItemUnlocked($0, state: state)
        }
        var events: [GameEvent] = []
        var scattered = 0
        for food in foods {
            guard FeedingSystem.foodCount(in: state) + scattered < config.food.groundMax else { break }
            guard state.wallet >= food.price else { continue }
            let room = config.food.groundMax - FeedingSystem.foodCount(in: state) - scattered
            let count = min(random.nextInt(in: 1..<(cap + 1)), room)
            for _ in 0..<count {
                guard state.wallet >= food.price else { break }
                state.wallet -= food.price
                let id = GroundItemID(state.nextEntityID)
                state.nextEntityID += 1
                state.groundItems.append(GroundItem(id: id,
                                                    kind: .food(itemID: food.id, assignedTo: nil, eatAt: nil),
                                                    spawnedAt: now))
                events.append(.groundItemSpawned(id))
                scattered += 1
            }
        }
        guard scattered > 0 else { return [] }
        events.insert(.walletChanged, at: 0)
        events += FeedingSystem.assignUnassignedFood(config: config, state: &state, now: now)
        return events
    }
}
