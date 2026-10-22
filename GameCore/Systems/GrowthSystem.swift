import Foundation

/// 成长与饱腹：幼崽在饱腹 > 0 且未生病时成长，吃饱加速；饱腹在线衰减。
public enum GrowthSystem {
    public static func isAdult(config: GameConfig, animal: AnimalState) -> Bool {
        guard let species = config.animal(id: animal.speciesID) else { return false }
        return animal.grownSeconds >= species.growthSeconds
    }

    public static func tick(config: GameConfig, state: inout GameState, dt: Double) -> [GameEvent] {
        var events: [GameEvent] = []
        let adultsBefore = state.adultsRaised

        for index in state.animals.indices {
            var animal = state.animals[index]
            guard let species = config.animal(id: animal.speciesID) else { continue }

            if !isAdult(config: config, animal: animal),
               animal.fullness > 0,
               animal.health >= config.health.sickBelow {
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

        if state.adultsRaised > adultsBefore {
            let before = UnlockSystem.unlockedItemIDs(config: config, adultsRaised: adultsBefore)
            let after = UnlockSystem.unlockedItemIDs(config: config, adultsRaised: state.adultsRaised)
            if before != after {
                events.append(.unlocksChanged)
            }
        }
        return events
    }
}
