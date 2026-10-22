import Foundation

public struct OfflineSummary: Equatable {
    /// 真实离开时长（可能超过结算上限）
    public let awaySeconds: Double
    /// 实际参与产币/成长的时长（不超过配置的 maxHours）
    public let effectiveSeconds: Double
    public let coinsEarned: Int
    public let grownUpAnimalIDs: [AnimalID]

    public init(awaySeconds: Double,
                effectiveSeconds: Double,
                coinsEarned: Int,
                grownUpAnimalIDs: [AnimalID]) {
        self.awaySeconds = awaySeconds
        self.effectiveSeconds = effectiveSeconds
        self.coinsEarned = coinsEarned
        self.grownUpAnimalIDs = grownUpAnimalIDs
    }
}

/// 离线结算（GDD D3 / 3.10）：
/// - 产币按配置效率直接入账，只计最近 maxHours；不经过钱袋与地面。
/// - 饱腹不下降、健康不变、不产便便。
/// - 幼崽按真实时间成长；若离线期间成年，产币按成年/幼崽两段分别计算。
/// - 抚摸加成在离线期间不计（会按真实时间过期）。
public enum OfflineSimulator {
    public static func settle(config: GameConfig,
                              state: GameState,
                              now: Date) -> (state: GameState, summary: OfflineSummary) {
        let awaySeconds = max(0, now.timeIntervalSince(state.lastTickAt))
        let earningSeconds = min(awaySeconds, config.offline.maxSeconds)
        // 成长按真实离开时间推进；只有产币受 maxHours 限制（GDD 3.10）。
        let earningWindowStart = awaySeconds - earningSeconds

        var newState = state
        var coinsEarned = 0
        var grownUp: [AnimalID] = []

        for index in newState.animals.indices {
            var animal = newState.animals[index]
            guard let species = config.animal(id: animal.speciesID) else { continue }

            let wasAdult = animal.grownSeconds >= species.growthSeconds
            let canGrow = !wasAdult && animal.fullness > 0 && animal.health >= config.health.sickBelow

            // 距 lastTickAt 多久成年；nil 表示结算结束时仍是幼崽。已成年记为 0。
            var adultAtOffset: Double? = wasAdult ? 0 : nil
            if canGrow {
                let rate = animal.fullness >= config.fullness.wellFedAtLeast
                    ? config.fullness.wellFedGrowthMultiplier
                    : 1
                let remaining = species.growthSeconds - animal.grownSeconds
                let secondsToAdult = remaining / rate
                let grownOffline = min(awaySeconds, secondsToAdult)
                animal.grownSeconds = min(animal.grownSeconds + grownOffline * rate, species.growthSeconds)
                if animal.grownSeconds >= species.growthSeconds {
                    adultAtOffset = secondsToAdult
                    grownUp.append(animal.id)
                }
            }

            if animal.health >= config.health.stopBelow,
               earningSeconds > 0,
               species.coinEverySeconds > 0,
               let tier = config.tier(for: animal.quality) {
                // 只对最后 earningSeconds 的窗口计收益；窗口内成年则拆成两段。
                let babySeconds: Double
                let adultSeconds: Double
                if let adultAtOffset {
                    let adultStart = max(earningWindowStart, adultAtOffset)
                    adultSeconds = max(0, awaySeconds - adultStart)
                    babySeconds = max(0, earningSeconds - adultSeconds)
                } else {
                    babySeconds = earningSeconds
                    adultSeconds = 0
                }

                let base = Double(species.coinAmount) * tier.coinMultiplier
                var multiplier = config.offline.coinEfficiency
                if animal.health < config.health.sickBelow {
                    multiplier *= config.coins.sickMultiplier
                }
                let payoutEquivalent = (base * config.coins.babyMultiplier * babySeconds
                    + base * adultSeconds) / species.coinEverySeconds * multiplier
                let total = payoutEquivalent + animal.coinRemainder
                let earned = Int(total.rounded(.down))
                animal.coinRemainder = total - Double(earned)
                coinsEarned += earned
                // 离线把这段时间全部折成收益，进度归零，避免回来后重复计时
                animal.coinProgress = 0
            }

            newState.animals[index] = animal
        }

        newState.wallet += coinsEarned
        newState.lifetimeEarned += coinsEarned
        newState.adultsRaised += grownUp.count
        newState.lastTickAt = now

        let summary = OfflineSummary(awaySeconds: awaySeconds,
                                     effectiveSeconds: earningSeconds,
                                     coinsEarned: coinsEarned,
                                     grownUpAnimalIDs: grownUp)
        return (newState, summary)
    }
}
