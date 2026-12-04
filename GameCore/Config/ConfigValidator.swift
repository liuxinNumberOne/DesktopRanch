import Foundation

/// 校验人类单位形态的配置。报错路径与 balance.json5 的字段路径一致，方便定位。
enum ConfigValidator {
    private static let movementValues = Set(GameConfig.Animal.Movement.allCases.map(\.rawValue))
    private static let itemKindValues = Set(GameConfig.ItemKind.allCases.map(\.rawValue))

    static func validate(_ document: BalanceDocument) throws {
        try validateStartAndSlots(document)
        try validateQuality(document.quality)
        let animalIDs = try validateAnimals(document.animals)
        let itemIDs = try validateItems(document.items)

        guard animalIDs.contains(document.start.giftAnimal) else {
            throw ConfigError.invalid(path: "start.giftAnimal",
                                      reason: "引用了不存在的动物 \(document.start.giftAnimal)")
        }
        guard let gift = document.animals.first(where: { $0.id == document.start.giftAnimal }) else {
            throw ConfigError.invalid(path: "start.giftAnimal", reason: "引用了不存在的动物")
        }
        guard gift.enabled else {
            throw ConfigError.invalid(path: "start.giftAnimal", reason: "赠送动物必须启用")
        }
        guard itemIDs.contains(document.start.quickFood) else {
            throw ConfigError.invalid(path: "start.quickFood",
                                      reason: "引用了不存在的物品 \(document.start.quickFood)")
        }
        guard let quickFood = document.items.first(where: { $0.id == document.start.quickFood }) else {
            throw ConfigError.invalid(path: "start.quickFood", reason: "引用了不存在的物品")
        }
        guard quickFood.kind == GameConfig.ItemKind.food.rawValue else {
            throw ConfigError.invalid(path: "start.quickFood", reason: "必须是 food 类型")
        }
        guard quickFood.enabled else {
            throw ConfigError.invalid(path: "start.quickFood", reason: "必须启用")
        }

        try validateFoodAndCoins(document)
        try validateHealth(document.health)
        try validateOfflineAndRelease(document)
        try validateFacilities(document.facilities)
        try validateDecorations(document.decorations)
        try validateNames(document.names)
        try validateTargets(document.targets)
    }

    private static func validateStartAndSlots(_ document: BalanceDocument) throws {
        if document.start.wallet < 0 {
            throw ConfigError.invalid(path: "start.wallet", reason: "必须 >= 0")
        }
        if document.slots.initial <= 0 {
            throw ConfigError.invalid(path: "slots.initial", reason: "必须 > 0")
        }
        for (index, price) in document.slots.prices.enumerated() where price < 0 {
            throw ConfigError.invalid(path: "slots.prices[\(index)]", reason: "必须 >= 0")
        }
    }

    private static func validateQuality(_ quality: BalanceDocument.QualitySection) throws {
        if quality.priceBase <= 0 {
            throw ConfigError.invalid(path: "quality.priceBase", reason: "必须 > 0")
        }
        var seen = Set<Quality>()
        for (index, tier) in quality.tiers.enumerated() {
            let path = "quality.tiers[\(index)]"
            guard let parsed = Quality(rawValue: tier.id) else {
                throw ConfigError.invalid(path: "\(path).id", reason: "未知品质 \(tier.id)")
            }
            guard seen.insert(parsed).inserted else {
                throw ConfigError.invalid(path: "\(path).id", reason: "重复的品质 \(tier.id)")
            }
            if tier.stars != parsed.stars {
                throw ConfigError.invalid(path: "\(path).stars", reason: "应为 \(parsed.stars)（与品质档位一致）")
            }
            if tier.coinMultiplier <= 0 {
                throw ConfigError.invalid(path: "\(path).coinMultiplier", reason: "必须 > 0")
            }
        }
        guard seen == Set(Quality.allCases) else {
            throw ConfigError.invalid(path: "quality.tiers", reason: "必须包含全部 5 档品质")
        }
    }

    private static func validateAnimals(_ animals: [BalanceDocument.Animal]) throws -> Set<String> {
        if animals.isEmpty {
            throw ConfigError.invalid(path: "animals", reason: "不能为空")
        }
        var ids = Set<String>()
        var enabledCount = 0
        for (index, animal) in animals.enumerated() {
            let path = "animals[\(index)]"
            if animal.id.isEmpty {
                throw ConfigError.invalid(path: "\(path).id", reason: "不能为空")
            }
            guard ids.insert(animal.id).inserted else {
                throw ConfigError.invalid(path: "\(path).id", reason: "重复的动物 id \(animal.id)")
            }
            if animal.enabled { enabledCount += 1 }
            if animal.price <= 0 {
                throw ConfigError.invalid(path: "\(path).price", reason: "必须 > 0")
            }
            if animal.growthMinutes <= 0 {
                throw ConfigError.invalid(path: "\(path).growthMinutes", reason: "必须 > 0")
            }
            if animal.coinAmount <= 0 {
                throw ConfigError.invalid(path: "\(path).coinAmount", reason: "必须 > 0")
            }
            if animal.coinEverySeconds <= 0 {
                throw ConfigError.invalid(path: "\(path).coinEverySeconds", reason: "必须 > 0")
            }
            if animal.bagPayouts <= 0 {
                throw ConfigError.invalid(path: "\(path).bagPayouts", reason: "必须 > 0")
            }
            if animal.poopEveryMinutes.count != 2 {
                throw ConfigError.invalid(path: "\(path).poopEveryMinutes", reason: "必须恰好两个值")
            }
            let poop = animal.poopEveryMinutes
            if poop[0] < 0 || poop[1] < poop[0] {
                throw ConfigError.invalid(path: "\(path).poopEveryMinutes", reason: "必须满足 0 <= 最短 <= 最长")
            }
            if !movementValues.contains(animal.movement) {
                throw ConfigError.invalid(path: "\(path).movement", reason: "未知移动方式 \(animal.movement)")
            }
            if let art = animal.art,
               GameConfig.Animal.ArtStyle(rawValue: art) == nil {
                throw ConfigError.invalid(path: "\(path).art", reason: "未知画风 \(art)（可选 pixel / smooth）")
            }
            if animal.pixels.adult <= 0 || animal.pixels.baby <= 0 {
                throw ConfigError.invalid(path: "\(path).pixels", reason: "像素尺寸必须 > 0")
            }
            if animal.habits.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                throw ConfigError.invalid(path: "\(path).habits", reason: "习性文案不能为空")
            }
        }
        if enabledCount == 0 {
            throw ConfigError.invalid(path: "animals", reason: "至少需要一种 enabled 动物")
        }
        return ids
    }

    private static func validateItems(_ items: [BalanceDocument.Item]) throws -> Set<String> {
        var ids = Set<String>()
        for (index, item) in items.enumerated() {
            let path = "items[\(index)]"
            if item.id.isEmpty {
                throw ConfigError.invalid(path: "\(path).id", reason: "不能为空")
            }
            guard ids.insert(item.id).inserted else {
                throw ConfigError.invalid(path: "\(path).id", reason: "重复的物品 id \(item.id)")
            }
            guard itemKindValues.contains(item.kind) else {
                throw ConfigError.invalid(path: "\(path).kind", reason: "未知物品类型 \(item.kind)")
            }
            if item.price < 0 {
                throw ConfigError.invalid(path: "\(path).price", reason: "必须 >= 0")
            }
            if item.unlockAdults < 0 {
                throw ConfigError.invalid(path: "\(path).unlockAdults", reason: "必须 >= 0")
            }
            switch GameConfig.ItemKind(rawValue: item.kind) {
            case .food:
                guard let fullness = item.fullness, fullness > 0 else {
                    throw ConfigError.invalid(path: "\(path).fullness", reason: "食物必须 > 0")
                }
            case .medicine:
                guard let health = item.health, health > 0 else {
                    throw ConfigError.invalid(path: "\(path).health", reason: "药品必须 > 0")
                }
            case .none:
                break
            }
        }
        return ids
    }

    private static func validateFoodAndCoins(_ document: BalanceDocument) throws {
        if document.food.groundMax < 0 {
            throw ConfigError.invalid(path: "food.groundMax", reason: "必须 >= 0")
        }
        if document.food.eatDelaySeconds < 0 {
            throw ConfigError.invalid(path: "food.eatDelaySeconds", reason: "必须 >= 0")
        }

        let coins = document.coins
        if coins.babyMultiplier <= 0 {
            throw ConfigError.invalid(path: "coins.babyMultiplier", reason: "必须 > 0")
        }
        if coins.petMultiplier <= 0 {
            throw ConfigError.invalid(path: "coins.petMultiplier", reason: "必须 > 0")
        }
        if coins.petMinutes < 0 {
            throw ConfigError.invalid(path: "coins.petMinutes", reason: "必须 >= 0")
        }
        if coins.sickMultiplier <= 0 {
            throw ConfigError.invalid(path: "coins.sickMultiplier", reason: "必须 > 0")
        }
        if !(0...100).contains(coins.bagIconAtPercent) {
            throw ConfigError.invalid(path: "coins.bagIconAtPercent", reason: "必须在 0~100 之间")
        }
        if coins.groundMax < 0 {
            throw ConfigError.invalid(path: "coins.groundMax", reason: "必须 >= 0")
        }
        if coins.dragDropEverySeconds <= 0 {
            throw ConfigError.invalid(path: "coins.dragDropEverySeconds", reason: "必须 > 0")
        }
        if !(0...100).contains(coins.dragCoinPercent) {
            throw ConfigError.invalid(path: "coins.dragCoinPercent", reason: "必须在 0~100 之间")
        }
        if document.fullness.initial < 0 || document.fullness.initial > 100 {
            throw ConfigError.invalid(path: "fullness.initial", reason: "必须在 0~100 之间")
        }
        if document.fullness.hoursFullToEmpty <= 0 {
            throw ConfigError.invalid(path: "fullness.hoursFullToEmpty", reason: "必须 > 0")
        }
        if !(0...100).contains(document.fullness.wellFedAtLeast)
            || !(0...100).contains(document.fullness.hungryBelow)
            || !(0...100).contains(document.fullness.seekFoodBelow) {
            throw ConfigError.invalid(path: "fullness", reason: "阈值必须在 0~100 之间")
        }
        if document.fullness.wellFedGrowthMultiplier <= 0 {
            throw ConfigError.invalid(path: "fullness.wellFedGrowthMultiplier", reason: "必须 > 0")
        }
    }

    private static func validateHealth(_ health: BalanceDocument.Health) throws {
        if !(0...100).contains(health.sickBelow) || !(0...100).contains(health.stopBelow) {
            throw ConfigError.invalid(path: "health", reason: "健康阈值必须在 0~100 之间")
        }
        if health.stopBelow > health.sickBelow {
            throw ConfigError.invalid(path: "health.stopBelow", reason: "必须 <= sickBelow")
        }
        if health.poopPenaltyAtLeast < 0 {
            throw ConfigError.invalid(path: "health.poopPenaltyAtLeast", reason: "必须 >= 0")
        }
        if health.poopPenaltyPerMinute < 0 || health.starvingPenaltyPerMinute < 0 || health.recoverPerMinute < 0 {
            throw ConfigError.invalid(path: "health", reason: "每分钟变化量必须 >= 0")
        }
        if health.maxPoopPerAnimal < 0 {
            throw ConfigError.invalid(path: "health.maxPoopPerAnimal", reason: "必须 >= 0")
        }
        if health.poopCleanReward < 0 {
            throw ConfigError.invalid(path: "health.poopCleanReward", reason: "必须 >= 0")
        }
    }

    private static func validateOfflineAndRelease(_ document: BalanceDocument) throws {
        if document.offline.afterSeconds < 0 {
            throw ConfigError.invalid(path: "offline.afterSeconds", reason: "必须 >= 0")
        }
        if !(0...1).contains(document.offline.coinEfficiency) {
            throw ConfigError.invalid(path: "offline.coinEfficiency", reason: "必须在 0~1 之间")
        }
        if document.offline.maxHours <= 0 {
            throw ConfigError.invalid(path: "offline.maxHours", reason: "必须 > 0")
        }
        if !(0...100).contains(document.release.refundPercent) {
            throw ConfigError.invalid(path: "release.refundPercent", reason: "必须在 0~100 之间")
        }
    }

    private static func validateFacilities(_ facilities: BalanceDocument.FacilitiesSection) throws {
        if facilities.upgradePriceMultiplier <= 0 {
            throw ConfigError.invalid(path: "facilities.upgradePriceMultiplier", reason: "必须 > 0")
        }
        var ids = Set<String>()
        for (index, facility) in facilities.list.enumerated() {
            let path = "facilities.list[\(index)]"
            if facility.id.isEmpty {
                throw ConfigError.invalid(path: "\(path).id", reason: "不能为空")
            }
            guard ids.insert(facility.id).inserted else {
                throw ConfigError.invalid(path: "\(path).id", reason: "重复的设施 id \(facility.id)")
            }
            if facility.price <= 0 {
                throw ConfigError.invalid(path: "\(path).price", reason: "必须 > 0")
            }
            if let intervals = facility.intervalSeconds {
                if intervals.isEmpty {
                    throw ConfigError.invalid(path: "\(path).intervalSeconds", reason: "不能为空")
                }
                for (level, seconds) in intervals.enumerated() where seconds <= 0 {
                    throw ConfigError.invalid(path: "\(path).intervalSeconds[\(level)]", reason: "必须 > 0")
                }
            }
            if let beeCounts = facility.beeCounts {
                if beeCounts.isEmpty {
                    throw ConfigError.invalid(path: "\(path).beeCounts", reason: "不能为空")
                }
                for (level, count) in beeCounts.enumerated() where count <= 0 {
                    throw ConfigError.invalid(path: "\(path).beeCounts[\(level)]", reason: "必须 > 0")
                }
                if let intervals = facility.intervalSeconds, intervals.count != beeCounts.count {
                    throw ConfigError.invalid(path: "\(path).beeCounts",
                                              reason: "长度必须与 intervalSeconds 一致（各等级一一对应）")
                }
            }
            if let maxLevel = facility.maxLevel, maxLevel <= 0 {
                throw ConfigError.invalid(path: "\(path).maxLevel", reason: "必须 > 0")
            }
            if let feedBelow = facility.feedBelow, !(0...100).contains(feedBelow) {
                throw ConfigError.invalid(path: "\(path).feedBelow", reason: "必须在 0~100 之间")
            }
            if let feedPerFoodMax = facility.feedPerFoodMax {
                guard !feedPerFoodMax.isEmpty else {
                    throw ConfigError.invalid(path: "\(path).feedPerFoodMax", reason: "数组不能为空")
                }
                guard feedPerFoodMax.allSatisfy({ (1...10).contains($0) }) else {
                    throw ConfigError.invalid(path: "\(path).feedPerFoodMax", reason: "每个等级的上限必须在 1~10 之间")
                }
            }
            if let rare = facility.rarePercentPerLevel, rare < 0 {
                throw ConfigError.invalid(path: "\(path).rarePercentPerLevel", reason: "必须 >= 0")
            }
        }
    }

    private static func validateDecorations(_ decorations: BalanceDocument.DecorationsSection) throws {
        if !(0...100).contains(decorations.refundPercent) {
            throw ConfigError.invalid(path: "decorations.refundPercent", reason: "必须在 0~100 之间")
        }
        if decorations.items.isEmpty {
            throw ConfigError.invalid(path: "decorations.items", reason: "不能为空")
        }
        var ids = Set<String>()
        for (index, item) in decorations.items.enumerated() {
            let path = "decorations.items[\(index)]"
            if item.id.isEmpty {
                throw ConfigError.invalid(path: "\(path).id", reason: "不能为空")
            }
            guard ids.insert(item.id).inserted else {
                throw ConfigError.invalid(path: "\(path).id", reason: "重复的装饰 id \(item.id)")
            }
            if item.price <= 0 {
                throw ConfigError.invalid(path: "\(path).price", reason: "必须 > 0")
            }
            if item.pixels <= 0 {
                throw ConfigError.invalid(path: "\(path).pixels", reason: "必须 > 0")
            }
        }
    }

    private static func validateNames(_ names: [String]) throws {
        if names.isEmpty {
            throw ConfigError.invalid(path: "names", reason: "不能为空")
        }
        for (index, name) in names.enumerated() where name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw ConfigError.invalid(path: "names[\(index)]", reason: "不能为空")
        }
    }

    private static func validateTargets(_ targets: BalanceDocument.Targets) throws {
        if targets.firstAdultWithinMinutes <= 0 {
            throw ConfigError.invalid(path: "targets.firstAdultWithinMinutes", reason: "必须 > 0")
        }
        if targets.buyFoxWithinMinutes <= 0 {
            throw ConfigError.invalid(path: "targets.buyFoxWithinMinutes", reason: "必须 > 0")
        }
        if targets.alpacaWithinHours <= 0 {
            throw ConfigError.invalid(path: "targets.alpacaWithinHours", reason: "必须 > 0")
        }
        if targets.slotsAtLeastAfter72h <= 0 {
            throw ConfigError.invalid(path: "targets.slotsAtLeastAfter72h", reason: "必须 > 0")
        }
        if targets.slotsFullWithinHours <= 0 {
            throw ConfigError.invalid(path: "targets.slotsFullWithinHours", reason: "必须 > 0")
        }
    }
}
