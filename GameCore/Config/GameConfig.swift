import Foundation

/// 解码并换算后的游戏配置：GameCore 其余代码只认这里的秒与速率，不碰人类单位。
/// 由 `GameConfigDecoder` 从 `balance.json5` 生成，校验不过不会产出实例。
public struct GameConfig: Equatable {
    public struct Start: Equatable {
        public let wallet: Int
        public let giftAnimalID: String
        public let quickFoodID: String
    }

    public struct Slots: Equatable {
        public let initial: Int
        public let upgradePrices: [Int]
    }

    public struct QualitySection: Equatable {
        public let priceBase: Double
        public let tiers: [Tier]
    }

    public struct Tier: Equatable {
        public let quality: Quality
        public let name: String
        public let stars: Int
        public let coinMultiplier: Double
        public let purchasable: Bool
    }

    public struct Animal: Equatable {
        public enum ArtStyle: String, CaseIterable, Equatable {
            case pixel
            case smooth
        }

        public enum Movement: String, CaseIterable, Equatable {
            case walk
            case hop
            case fly
            case bounce
            case slow
            case crawl
        }

        public let id: String
        public let name: String
        public let enabled: Bool
        public let price: Int
        public let growthSeconds: Double
        public let coinAmount: Int
        public let coinEverySeconds: Double
        public let bagPayouts: Int
        public let poopIntervalSeconds: ClosedRange<Double>
        public let movement: Movement
        /// 画风：pixel = 最近邻；smooth = 线性过滤（非像素重绘素材）
        public let artStyle: ArtStyle
        public let adultPixels: Int
        public let babyPixels: Int
    }

    public struct Fullness: Equatable {
        public let initial: Double
        /// 在线时每秒下降的饱腹度
        public let decayPerSecond: Double
        public let wellFedAtLeast: Double
        public let wellFedGrowthMultiplier: Double
        public let hungryBelow: Double
        public let seekFoodBelow: Double
    }

    public enum ItemKind: String, CaseIterable, Equatable {
        case food
        case medicine
    }

    public struct Item: Equatable {
        public let id: String
        public let name: String
        public let kind: ItemKind
        public let enabled: Bool
        public let price: Int
        public let fullness: Double?
        public let health: Double?
        public let unlockAdults: Int
    }

    public struct Food: Equatable {
        public let groundMax: Int
        public let eatDelaySeconds: Double
    }

    public struct Coins: Equatable {
        public let babyMultiplier: Double
        public let petMultiplier: Double
        public let petSeconds: Double
        public let sickMultiplier: Double
        public let bagIconAtPercent: Double
        public let groundMax: Int
        public let dragDropEverySeconds: Double
        public let dragCoinPercent: Double
    }

    public struct Health: Equatable {
        public let sickBelow: Double
        public let stopBelow: Double
        public let poopPenaltyAtLeast: Int
        public let poopPenaltyPerMinute: Double
        public let starvingPenaltyPerMinute: Double
        public let recoverPerMinute: Double
        public let maxPoopPerAnimal: Int
        public let poopCleanReward: Int
    }

    public struct Offline: Equatable {
        public let afterSeconds: Double
        public let coinEfficiency: Double
        public let maxSeconds: Double
    }

    public struct Release: Equatable {
        public let refundPercent: Double
    }

    public struct Facilities: Equatable {
        public struct Facility: Equatable {
            public let id: String
            public let name: String
            public let price: Int
            public let intervalSeconds: [Double]
            /// 各等级放出的蜜蜂数（金币蜂巢专属）
            public let beeCounts: [Int]?
            public let maxLevel: Int?
            public let feedBelow: Double?
            public let rarePercentPerLevel: Double?

            /// 指定等级放出的蜜蜂数；没有配置该字段或等级越界时返回 0
            public func beeCount(level: Int) -> Int {
                guard let beeCounts, !beeCounts.isEmpty else { return 0 }
                let index = min(max(level - 1, 0), beeCounts.count - 1)
                return beeCounts[index]
            }
        }

        public let upgradePriceMultiplier: Double
        public let list: [Facility]
    }

    public struct Decoration: Equatable {
        public let id: String
        public let name: String
        public let price: Int
        public let pixels: Int
    }

    public struct Decorations: Equatable {
        public let refundPercent: Double
        public let list: [Decoration]
    }

    public struct Targets: Equatable {
        public let firstAdultWithinMinutes: Double
        public let buyFoxWithinMinutes: Double
        public let alpacaWithinHours: Double
        public let slotsAtLeastAfter72h: Int
    }

    public let version: Int
    public let start: Start
    public let slots: Slots
    public let quality: QualitySection
    public let animals: [Animal]
    public let fullness: Fullness
    public let items: [Item]
    public let food: Food
    public let coins: Coins
    public let health: Health
    public let offline: Offline
    public let release: Release
    public let facilities: Facilities
    public let decorations: Decorations
    public let names: [String]
    public let targets: Targets

    public var maxSlots: Int {
        slots.initial + slots.upgradePrices.count
    }

    public var enabledAnimals: [Animal] {
        animals.filter(\.enabled)
    }

    public func animal(id: String) -> Animal? {
        animals.first { $0.id == id }
    }

    public func item(id: String) -> Item? {
        items.first { $0.id == id }
    }

    public func facility(id: String) -> Facilities.Facility? {
        facilities.list.first { $0.id == id }
    }

    public func decoration(id: String) -> Decoration? {
        decorations.list.first { $0.id == id }
    }

    public func tier(for quality: Quality) -> Tier? {
        self.quality.tiers.first { $0.quality == quality }
    }
}
