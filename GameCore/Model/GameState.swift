import Foundation

/// 存档主体。派生值一律不存储：成年、钱袋容量、心情、生病/停产都由配置与字段推出。
public struct GameState: Codable, Equatable {
    public var wallet: Int
    public var lifetimeEarned: Int
    public var unlockedSlots: Int
    public var adultsRaised: Int
    public var quickFoodID: String
    public var animals: [AnimalState]
    public var groundItems: [GroundItem]
    public var facilities: [String: FacilityState]
    public var decorations: [DecorationState]
    public var nextEntityID: UInt64
    public var lastTickAt: Date

    public init(wallet: Int,
                lifetimeEarned: Int,
                unlockedSlots: Int,
                adultsRaised: Int,
                quickFoodID: String,
                animals: [AnimalState],
                groundItems: [GroundItem],
                facilities: [String: FacilityState],
                nextEntityID: UInt64,
                lastTickAt: Date,
                decorations: [DecorationState] = []) {
        self.wallet = wallet
        self.lifetimeEarned = lifetimeEarned
        self.unlockedSlots = unlockedSlots
        self.adultsRaised = adultsRaised
        self.quickFoodID = quickFoodID
        self.animals = animals
        self.groundItems = groundItems
        self.facilities = facilities
        self.decorations = decorations
        self.nextEntityID = nextEntityID
        self.lastTickAt = lastTickAt
    }
}

public struct DecorationState: Codable, Equatable {
    public let id: DecorationID
    public let itemID: String
    public var xPercent: Double

    public init(id: DecorationID, itemID: String, xPercent: Double) {
        self.id = id
        self.itemID = itemID
        self.xPercent = xPercent
    }
}

public struct AnimalState: Codable, Equatable {
    public let id: AnimalID
    public let speciesID: String
    public let quality: Quality
    public var name: String
    public var grownSeconds: Double
    public var fullness: Double
    public var health: Double
    public var storedCoins: Int
    public var coinProgress: Double
    public var coinRemainder: Double
    public var poopCountdown: Double
    public var petBuffUntil: Date?

    public init(id: AnimalID,
                speciesID: String,
                quality: Quality,
                name: String,
                grownSeconds: Double = 0,
                fullness: Double,
                health: Double = 100,
                storedCoins: Int = 0,
                coinProgress: Double = 0,
                coinRemainder: Double = 0,
                poopCountdown: Double = 0,
                petBuffUntil: Date? = nil) {
        self.id = id
        self.speciesID = speciesID
        self.quality = quality
        self.name = name
        self.grownSeconds = grownSeconds
        self.fullness = fullness
        self.health = health
        self.storedCoins = storedCoins
        self.coinProgress = coinProgress
        self.coinRemainder = coinRemainder
        self.poopCountdown = poopCountdown
        self.petBuffUntil = petBuffUntil
    }
}

public struct GroundItem: Codable, Equatable {
    public enum Kind: Codable, Equatable {
        case coin(value: Int)
        case poop(owner: AnimalID)
        case food(itemID: String, assignedTo: AnimalID?, eatAt: Date?)
        /// 地面药品：生病动物自动认领，到点吃掉恢复健康（位置由表现层随机）
        case medicine(itemID: String, assignedTo: AnimalID?, takeAt: Date?)
    }

    public let id: GroundItemID
    public var kind: Kind
    public let spawnedAt: Date

    public init(id: GroundItemID, kind: Kind, spawnedAt: Date) {
        self.id = id
        self.kind = kind
        self.spawnedAt = spawnedAt
    }
}

public struct FacilityState: Codable, Equatable {
    public var level: Int
    public var nextActionAt: Date?

    public init(level: Int, nextActionAt: Date? = nil) {
        self.level = level
        self.nextActionAt = nextActionAt
    }
}
