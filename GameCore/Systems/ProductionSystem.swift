import Foundation

/// 产币：按周期存入钱袋，满袋后溢出的部分掉到地面；地面金币到上限时最早一枚自动入账。
public enum ProductionSystem {
    /// 钱袋容量 = 单次产币 × 存币次数 × 品质倍率（抚摸/生病倍率不改变容量）
    public static func bagCapacity(config: GameConfig, animal: AnimalState) -> Int {
        guard let species = config.animal(id: animal.speciesID),
              let tier = config.tier(for: animal.quality) else { return 0 }
        return Int((Double(species.coinAmount) * Double(species.bagPayouts) * tier.coinMultiplier).rounded())
    }

    /// 单次基础产币（含幼崽/生病倍率，不含抚摸加成）
    public static func coinPerPayout(config: GameConfig, animal: AnimalState) -> Double {
        guard let species = config.animal(id: animal.speciesID),
              let tier = config.tier(for: animal.quality) else { return 0 }
        var amount = Double(species.coinAmount) * tier.coinMultiplier
        if !GrowthSystem.isAdult(config: config, animal: animal) {
            amount *= config.coins.babyMultiplier
        }
        if isSick(config: config, animal: animal) {
            amount *= config.coins.sickMultiplier
        }
        return amount
    }

    public static func isSick(config: GameConfig, animal: AnimalState) -> Bool {
        animal.health < config.health.sickBelow
    }

    public static func isProducing(config: GameConfig, animal: AnimalState) -> Bool {
        animal.health >= config.health.stopBelow
    }

    public static func tick(config: GameConfig, state: inout GameState, dt: Double, now: Date) -> [GameEvent] {
        var events: [GameEvent] = []

        for index in state.animals.indices {
            var animal = state.animals[index]
            guard let species = config.animal(id: animal.speciesID),
                  isProducing(config: config, animal: animal),
                  species.coinEverySeconds > 0 else { continue }

            animal.coinProgress += dt
            let interval = species.coinEverySeconds
            while animal.coinProgress >= interval {
                animal.coinProgress -= interval

                var amount = coinPerPayout(config: config, animal: animal)
                if let until = animal.petBuffUntil, now < until {
                    amount *= config.coins.petMultiplier
                }
                amount += animal.coinRemainder
                let payout = Int(amount.rounded(.down))
                animal.coinRemainder = amount - Double(payout)
                guard payout > 0 else { continue }

                let space = max(0, bagCapacity(config: config, animal: animal) - animal.storedCoins)
                let toBag = min(payout, space)
                animal.storedCoins += toBag
                let overflow = payout - toBag
                if overflow > 0 {
                    events += spawnCoin(config: config, state: &state, value: overflow, at: now)
                }
                events.append(.animalStatusChanged(animal.id))
            }
            state.animals[index] = animal
        }
        return events
    }

    public static func spawnCoin(config: GameConfig, state: inout GameState, value: Int, at now: Date) -> [GameEvent] {
        guard value > 0 else { return [] }
        var events: [GameEvent] = []

        if config.coins.groundMax <= 0 {
            state.wallet += value
            state.lifetimeEarned += value
            return [.walletChanged]
        }

        if coinCount(in: state) >= config.coins.groundMax,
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

    /// 拖拽掉币：从钱袋取出一小枚放到地上，总额不变（只是换个方式拿出来）。
    /// 面值 = max(1, 单次产币 × dragCoinPercent%)，钱袋不足时取剩余全部。
    public static func dragStep(config: GameConfig,
                                state: inout GameState,
                                animalID: AnimalID,
                                now: Date) -> Result<[GameEvent], GameError> {
        guard let index = state.animals.firstIndex(where: { $0.id == animalID }) else {
            return .failure(.unknownAnimal(animalID))
        }
        guard state.animals[index].storedCoins > 0 else {
            return .success([])
        }

        let payout = coinPerPayout(config: config, animal: state.animals[index])
        let nominal = max(1, Int((payout * config.coins.dragCoinPercent / 100).rounded()))
        let value = min(nominal, state.animals[index].storedCoins)
        state.animals[index].storedCoins -= value

        var events: [GameEvent] = [.animalStatusChanged(animalID)]
        events += spawnCoin(config: config, state: &state, value: value, at: now)
        return .success(events)
    }

    public static func coinCount(in state: GameState) -> Int {
        state.groundItems.reduce(0) { count, item in
            if case .coin = item.kind { return count + 1 }
            return count
        }
    }
}
