import Foundation

/// 把已通过校验的人类单位配置换算成 GameCore 内部单位（秒、每秒速率）。
enum ConfigMapper {
    static func map(_ document: BalanceDocument) throws -> GameConfig {
        let tiers = try document.quality.tiers.map { tier -> GameConfig.Tier in
            guard let quality = Quality(rawValue: tier.id) else {
                throw ConfigError.invalid(path: "quality.tiers", reason: "未知品质 \(tier.id)")
            }
            return GameConfig.Tier(quality: quality,
                                   name: tier.name,
                                   stars: tier.stars,
                                   coinMultiplier: tier.coinMultiplier,
                                   purchasable: tier.purchasable)
        }

        let animals = try document.animals.map { animal -> GameConfig.Animal in
            guard let movement = GameConfig.Animal.Movement(rawValue: animal.movement) else {
                throw ConfigError.invalid(path: "animals[\(animal.id)].movement",
                                          reason: "未知移动方式 \(animal.movement)")
            }
            guard animal.poopEveryMinutes.count == 2 else {
                throw ConfigError.invalid(path: "animals[\(animal.id)].poopEveryMinutes",
                                          reason: "必须恰好两个值")
            }
            return GameConfig.Animal(id: animal.id,
                                     name: animal.name,
                                     enabled: animal.enabled,
                                     price: animal.price,
                                     growthSeconds: animal.growthMinutes * 60,
                                     coinAmount: animal.coinAmount,
                                     coinEverySeconds: animal.coinEverySeconds,
                                     bagPayouts: animal.bagPayouts,
                                     poopIntervalSeconds: (animal.poopEveryMinutes[0] * 60)...(animal.poopEveryMinutes[1] * 60),
                                     movement: movement,
                                     artStyle: GameConfig.Animal.ArtStyle(rawValue: animal.art ?? "pixel") ?? .pixel,
                                     adultPixels: animal.pixels.adult,
                                     babyPixels: animal.pixels.baby,
                                     habits: animal.habits)
        }

        let items = try document.items.map { item -> GameConfig.Item in
            guard let kind = GameConfig.ItemKind(rawValue: item.kind) else {
                throw ConfigError.invalid(path: "items[\(item.id)].kind", reason: "未知物品类型 \(item.kind)")
            }
            return GameConfig.Item(id: item.id,
                                   name: item.name,
                                   kind: kind,
                                   enabled: item.enabled,
                                   price: item.price,
                                   fullness: item.fullness,
                                   health: item.health,
                                   unlockAdults: item.unlockAdults)
        }

        let facilities = document.facilities.list.map { facility in
            GameConfig.Facilities.Facility(id: facility.id,
                                           name: facility.name,
                                           price: facility.price,
                                           intervalSeconds: facility.intervalSeconds ?? [],
                                           beeCounts: facility.beeCounts,
                                           maxLevel: facility.maxLevel,
                                           feedBelow: facility.feedBelow,
                                           feedPerFoodMax: facility.feedPerFoodMax,
                                           rarePercentPerLevel: facility.rarePercentPerLevel)
        }

        let decorations = document.decorations.items.map { item in
            GameConfig.Decoration(id: item.id,
                                  name: item.name,
                                  price: item.price,
                                  pixels: item.pixels)
        }

        return GameConfig(
            version: document.version,
            start: GameConfig.Start(wallet: document.start.wallet,
                                    giftAnimalID: document.start.giftAnimal,
                                    quickFoodID: document.start.quickFood),
            slots: GameConfig.Slots(initial: document.slots.initial,
                                    upgradePrices: document.slots.prices),
            quality: GameConfig.QualitySection(priceBase: document.quality.priceBase, tiers: tiers),
            animals: animals,
            fullness: GameConfig.Fullness(initial: document.fullness.initial,
                                          decayPerSecond: 100 / (document.fullness.hoursFullToEmpty * 3600),
                                          wellFedAtLeast: document.fullness.wellFedAtLeast,
                                          wellFedGrowthMultiplier: document.fullness.wellFedGrowthMultiplier,
                                          hungryBelow: document.fullness.hungryBelow,
                                          seekFoodBelow: document.fullness.seekFoodBelow),
            items: items,
            food: GameConfig.Food(groundMax: document.food.groundMax,
                                  eatDelaySeconds: document.food.eatDelaySeconds),
            coins: GameConfig.Coins(babyMultiplier: document.coins.babyMultiplier,
                                    petMultiplier: document.coins.petMultiplier,
                                    petSeconds: document.coins.petMinutes * 60,
                                    sickMultiplier: document.coins.sickMultiplier,
                                    bagIconAtPercent: document.coins.bagIconAtPercent,
                                    groundMax: document.coins.groundMax,
                                    dragDropEverySeconds: document.coins.dragDropEverySeconds,
                                    dragCoinPercent: document.coins.dragCoinPercent),
            health: GameConfig.Health(sickBelow: document.health.sickBelow,
                                      stopBelow: document.health.stopBelow,
                                      poopPenaltyAtLeast: document.health.poopPenaltyAtLeast,
                                      poopPenaltyPerMinute: document.health.poopPenaltyPerMinute,
                                      starvingPenaltyPerMinute: document.health.starvingPenaltyPerMinute,
                                      recoverPerMinute: document.health.recoverPerMinute,
                                      maxPoopPerAnimal: document.health.maxPoopPerAnimal,
                                      poopCleanReward: document.health.poopCleanReward),
            offline: GameConfig.Offline(afterSeconds: document.offline.afterSeconds,
                                        coinEfficiency: document.offline.coinEfficiency,
                                        maxSeconds: document.offline.maxHours * 3600),
            release: GameConfig.Release(refundPercent: document.release.refundPercent),
            facilities: GameConfig.Facilities(upgradePriceMultiplier: document.facilities.upgradePriceMultiplier,
                                              list: facilities),
            decorations: GameConfig.Decorations(refundPercent: document.decorations.refundPercent,
                                                 list: decorations),
            names: document.names,
            targets: GameConfig.Targets(firstAdultWithinMinutes: document.targets.firstAdultWithinMinutes,
                                        buyFoxWithinMinutes: document.targets.buyFoxWithinMinutes,
                                        alpacaWithinHours: document.targets.alpacaWithinHours,
                                        slotsAtLeastAfter72h: document.targets.slotsAtLeastAfter72h,
                                        slotsFullWithinHours: document.targets.slotsFullWithinHours)
        )
    }
}
