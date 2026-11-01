import Foundation

/// 照料：便便产出、健康结算、药品、便便清理（GDD 3.5）。
public enum CareSystem {
    public static func isSick(config: GameConfig, animal: AnimalState) -> Bool {
        animal.health < config.health.sickBelow
    }

    /// 每只动物名下的便便数量，供健康结算与产便上限共用。
    public static func poopCounts(in state: GameState) -> [AnimalID: Int] {
        var counts: [AnimalID: Int] = [:]
        for item in state.groundItems {
            if case let .poop(owner) = item.kind {
                counts[owner, default: 0] += 1
            }
        }
        return counts
    }

    /// 单次 tick 的照料推进：先产便，再按"名下便便 / 饥饿"结算健康。
    public static func tick(config: GameConfig,
                            state: inout GameState,
                            dt: Double,
                            now: Date,
                            random: RandomSource) -> [GameEvent] {
        var events: [GameEvent] = []
        var poopCounts = Self.poopCounts(in: state)

        for index in state.animals.indices {
            var animal = state.animals[index]
            guard let species = config.animal(id: animal.speciesID) else { continue }

            animal.poopCountdown -= dt
            if animal.poopCountdown <= 0 {
                let owned = poopCounts[animal.id] ?? 0
                // 达到上限时只重置计时，不产便；否则清理掉一坨会立刻补一坨，永远降不下来
                if owned < config.health.maxPoopPerAnimal {
                    let id = GroundItemID(state.nextEntityID)
                    state.nextEntityID += 1
                    state.groundItems.append(GroundItem(id: id, kind: .poop(owner: animal.id), spawnedAt: now))
                    poopCounts[animal.id] = owned + 1
                    events.append(.groundItemSpawned(id))
                }
                animal.poopCountdown = randomPoopInterval(species: species, random: random)
            }

            let owned = poopCounts[animal.id] ?? 0
            var perMinute = 0.0
            if owned >= config.health.poopPenaltyAtLeast {
                perMinute -= config.health.poopPenaltyPerMinute
            }
            if animal.fullness <= 0 {
                perMinute -= config.health.starvingPenaltyPerMinute
            }
            if perMinute == 0 {
                perMinute = config.health.recoverPerMinute
            }
            animal.health = min(100, max(0, animal.health + perMinute * dt / 60))

            state.animals[index] = animal
        }
        return events
    }

    public static func randomPoopInterval(species: GameConfig.Animal, random: RandomSource) -> Double {
        let interval = species.poopIntervalSeconds
        return interval.lowerBound + (interval.upperBound - interval.lowerBound) * random.nextDouble()
    }

    /// 地面药品：把没人认领的药分配给健康最低的生病动物（无人生病则留在地面等下轮）。
    /// 一只动物同时只认领一个地面物（食物与药合并计数），避免同一只同时奔向两处。
    public static func assignUnassignedMedicine(config: GameConfig, state: inout GameState, now: Date) -> [GameEvent] {
        var events: [GameEvent] = []
        var claimedAnimals = Set<AnimalID>()
        for item in state.groundItems {
            switch item.kind {
            case let .food(_, assignedTo, _), let .medicine(_, assignedTo, _):
                if let assignedTo {
                    claimedAnimals.insert(assignedTo)
                }
            case .coin, .poop:
                break
            }
        }

        for index in state.groundItems.indices {
            guard case let .medicine(itemID, assignedTo, _) = state.groundItems[index].kind,
                  assignedTo == nil else { continue }
            guard let candidate = state.animals
                .filter({ isSick(config: config, animal: $0) && !claimedAnimals.contains($0.id) })
                .min(by: { $0.health < $1.health }) else { break }

            let takeAt = now.addingTimeInterval(config.food.eatDelaySeconds)
            state.groundItems[index].kind = .medicine(itemID: itemID, assignedTo: candidate.id, takeAt: takeAt)
            claimedAnimals.insert(candidate.id)
            events.append(.foodAssigned(state.groundItems[index].id, to: candidate.id))
        }
        return events
    }

    /// 到点吃掉已认领的地面药：恢复健康（上限 100），移除物品。
    /// 认领的动物已消失时药退回无人认领状态，等下一轮重新分配。
    public static func takeDueMedicine(config: GameConfig, state: inout GameState, now: Date) -> [GameEvent] {
        var events: [GameEvent] = []
        var indicesToRemove: [Int] = []

        for index in state.groundItems.indices {
            guard case let .medicine(itemID, assignedTo, takeAt) = state.groundItems[index].kind,
                  let animalID = assignedTo else { continue }
            guard let takeAt, takeAt <= now else { continue }

            guard let animalIndex = state.animals.firstIndex(where: { $0.id == animalID }),
                  let item = config.item(id: itemID) else {
                state.groundItems[index].kind = .medicine(itemID: itemID, assignedTo: nil, takeAt: nil)
                continue
            }

            state.animals[animalIndex].health = min(100, state.animals[animalIndex].health + (item.health ?? 0))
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

    /// 用药：扣钱并把健康补上去；重病需两剂由"单剂 +40"自然产生，不做特判。
    public static func useMedicine(config: GameConfig,
                                   state: inout GameState,
                                   animalID: AnimalID,
                                   itemID: String) -> Result<[GameEvent], GameError> {
        guard let item = config.item(id: itemID) else {
            return .failure(.unknownItem(itemID))
        }
        guard item.kind == .medicine else {
            return .failure(.itemNotMedicine(itemID))
        }
        guard item.enabled, UnlockSystem.isItemUnlocked(item, state: state) else {
            return .failure(.itemNotUnlocked(itemID))
        }
        guard let index = state.animals.firstIndex(where: { $0.id == animalID }) else {
            return .failure(.unknownAnimal(animalID))
        }
        guard state.wallet >= item.price else {
            return .failure(.notEnoughCoins(required: item.price, current: state.wallet))
        }

        state.wallet -= item.price
        state.animals[index].health = min(100, state.animals[index].health + (item.health ?? 0))
        return .success([.walletChanged, .animalStatusChanged(animalID)])
    }

    /// 一键治疗：每只生病动物连续用药，直到健康回到生病线以上，或金币不够下一剂。
    public static func treatAllSick(config: GameConfig,
                                    state: inout GameState,
                                    itemID: String) -> Result<[GameEvent], GameError> {
        guard let item = config.item(id: itemID) else {
            return .failure(.unknownItem(itemID))
        }
        guard item.kind == .medicine else {
            return .failure(.itemNotMedicine(itemID))
        }
        guard item.enabled, UnlockSystem.isItemUnlocked(item, state: state) else {
            return .failure(.itemNotUnlocked(itemID))
        }

        let targets = state.animals.filter { isSick(config: config, animal: $0) }.map(\.id)
        guard !targets.isEmpty else {
            return .failure(.noSickAnimals)
        }

        let dose = item.health ?? 0
        var events: [GameEvent] = []
        var treatedAnyone = false
        for animalID in targets {
            while let index = state.animals.firstIndex(where: { $0.id == animalID }),
                  isSick(config: config, animal: state.animals[index]) {
                guard state.wallet >= item.price else {
                    if !treatedAnyone {
                        return .failure(.notEnoughCoins(required: item.price, current: state.wallet))
                    }
                    return .success(events)
                }
                state.wallet -= item.price
                state.animals[index].health = min(100, state.animals[index].health + dose)
                if !events.contains(.walletChanged) {
                    events.append(.walletChanged)
                }
                if !events.contains(.animalStatusChanged(animalID)) {
                    events.append(.animalStatusChanged(animalID))
                }
                treatedAnyone = true
            }
        }
        return .success(events)
    }

    /// 清理便便：移除并给奖励。
    public static func cleanPoop(config: GameConfig,
                                 state: inout GameState,
                                 itemID: GroundItemID) -> Result<[GameEvent], GameError> {
        guard let index = state.groundItems.firstIndex(where: { $0.id == itemID }) else {
            return .failure(.groundItemNotFound(itemID))
        }
        guard case .poop = state.groundItems[index].kind else {
            return .failure(.groundItemNotCollectable(itemID))
        }
        state.groundItems.remove(at: index)
        state.wallet += config.health.poopCleanReward
        state.lifetimeEarned += config.health.poopCleanReward
        return .success([.walletChanged, .groundItemRemoved(itemID)])
    }
}
