import Foundation

/// balance.json5 的原始形态：字段名与单位（分钟/小时/百分比）和文件一一对应。
/// 人类单位只在这一层和 `ConfigValidator` 里出现；映射成 `GameConfig` 后统一为秒。
struct BalanceDocument: Decodable {
    struct Start: Decodable {
        let wallet: Int
        let giftAnimal: String
        let quickFood: String
    }

    struct Slots: Decodable {
        let initial: Int
        let prices: [Int]
    }

    struct QualitySection: Decodable {
        struct Tier: Decodable {
            let id: String
            let name: String
            let stars: Int
            let coinMultiplier: Double
            let purchasable: Bool
        }

        let priceBase: Double
        let tiers: [Tier]
    }

    struct Animal: Decodable {
        struct Pixels: Decodable {
            let adult: Int
            let baby: Int
        }

        let id: String
        let name: String
        let enabled: Bool
        let price: Int
        let growthMinutes: Double
        let coinAmount: Int
        let coinEverySeconds: Double
        let bagPayouts: Int
        let poopEveryMinutes: [Double]
        let movement: String
        let art: String?
        let pixels: Pixels
        /// 习性描述文案（详情面板展示用）
        let habits: String
    }

    struct Fullness: Decodable {
        let initial: Double
        let hoursFullToEmpty: Double
        let wellFedAtLeast: Double
        let wellFedGrowthMultiplier: Double
        let hungryBelow: Double
        let seekFoodBelow: Double
    }

    struct Item: Decodable {
        let id: String
        let name: String
        let kind: String
        let enabled: Bool
        let price: Int
        let fullness: Double?
        let health: Double?
        let unlockAdults: Int
    }

    struct Food: Decodable {
        let groundMax: Int
        let eatDelaySeconds: Double
    }

    struct Coins: Decodable {
        let babyMultiplier: Double
        let petMultiplier: Double
        let petMinutes: Double
        let sickMultiplier: Double
        let bagIconAtPercent: Double
        let groundMax: Int
        let dragDropEverySeconds: Double
        let dragCoinPercent: Double
    }

    struct Health: Decodable {
        let sickBelow: Double
        let stopBelow: Double
        let poopPenaltyAtLeast: Int
        let poopPenaltyPerMinute: Double
        let starvingPenaltyPerMinute: Double
        let recoverPerMinute: Double
        let maxPoopPerAnimal: Int
        let poopCleanReward: Int
    }

    struct Offline: Decodable {
        let afterSeconds: Double
        let coinEfficiency: Double
        let maxHours: Double
    }

    struct Release: Decodable {
        let refundPercent: Double
    }

    struct FacilitiesSection: Decodable {
        struct Facility: Decodable {
            let id: String
            let name: String
            let price: Int
            let intervalSeconds: [Double]?
            let beeCounts: [Int]?
            let maxLevel: Int?
            let feedBelow: Double?
            let feedPerFoodMax: [Int]?
            let rarePercentPerLevel: Double?
        }

        let upgradePriceMultiplier: Double
        let list: [Facility]
    }

    struct DecorationsSection: Decodable {
        struct Item: Decodable {
            let id: String
            let name: String
            let price: Int
            let pixels: Int
        }

        let refundPercent: Double
        let items: [Item]
    }

    struct Targets: Decodable {
        let firstAdultWithinMinutes: Double
        let buyFoxWithinMinutes: Double
        let alpacaWithinHours: Double
        let slotsAtLeastAfter72h: Int
        let slotsFullWithinHours: Double
    }

    let version: Int
    let start: Start
    let slots: Slots
    let quality: QualitySection
    let animals: [Animal]
    let fullness: Fullness
    let items: [Item]
    let food: Food
    let coins: Coins
    let health: Health
    let offline: Offline
    let release: Release
    let facilities: FacilitiesSection
    let decorations: DecorationsSection
    let names: [String]
    let targets: Targets
}
