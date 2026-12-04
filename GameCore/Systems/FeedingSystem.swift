import Foundation

/// 投喂：到点吃掉 + 把无人认领的食物分配给最饿的动物。
/// 吃到时间在分配时就定好，不等表现层回报（ARCHITECTURE 5.3）。
public enum FeedingSystem {
    public static func eatDueFood(config: GameConfig, state: inout GameState, now: Date) -> [GameEvent] {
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

    /// 把没人要的食物分配给"饱腹最低、低于 seekFoodBelow 且尚未被分配"的动物。
    public static func assignUnassignedFood(config: GameConfig, state: inout GameState, now: Date) -> [GameEvent] {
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

    /// 地面食物与药品总数（两者共用投放上限 config.food.groundMax）
    public static func foodCount(in state: GameState) -> Int {
        var count = 0
        for item in state.groundItems {
            switch item.kind {
            case .food, .medicine:
                count += 1
            default:
                break
            }
        }
        return count
    }
}
