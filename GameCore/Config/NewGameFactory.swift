import Foundation

/// 新存档的初始状态：赠兔、金币、快捷食物、初始栏位全部来自配置，不硬编码。
public enum NewGameFactory {
    public static func make(config: GameConfig, now: Date, random: RandomSource) throws -> GameState {
        guard let species = config.animal(id: config.start.giftAnimalID) else {
            throw ConfigError.invalid(path: "start.giftAnimal",
                                      reason: "引用了不存在的动物 \(config.start.giftAnimalID)")
        }
        guard !config.names.isEmpty else {
            throw ConfigError.invalid(path: "names", reason: "不能为空")
        }

        let name = config.names[random.nextInt(in: 0..<config.names.count)]
        let interval = species.poopIntervalSeconds
        let poopCountdown = interval.lowerBound
            + (interval.upperBound - interval.lowerBound) * random.nextDouble()

        let starter = AnimalState(id: AnimalID(1),
                                  speciesID: species.id,
                                  quality: .common,
                                  name: name,
                                  fullness: config.fullness.initial,
                                  poopCountdown: poopCountdown)

        return GameState(wallet: config.start.wallet,
                         lifetimeEarned: 0,
                         unlockedSlots: config.slots.initial,
                         adultsRaised: 0,
                         quickFoodID: config.start.quickFoodID,
                         animals: [starter],
                         groundItems: [],
                         facilities: [:],
                         breeding: nil,
                         nextEntityID: 2,
                         lastTickAt: now)
    }
}
