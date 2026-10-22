import Foundation

public enum GameCommand: Equatable {
    case buyAnimal(speciesID: String, quality: Quality)
    case release(AnimalID)
    case buySlot
    case setQuickFood(itemID: String)
    case tapAnimal(AnimalID)
    case dropFood(itemID: String)
    case pickUp(GroundItemID)
}

public enum GameEvent: Equatable {
    case walletChanged
    case animalAdded(AnimalID)
    case animalRemoved(AnimalID)
    case animalGrewUp(AnimalID)
    case animalStatusChanged(AnimalID)
    case animalPetted(AnimalID)
    case groundItemSpawned(GroundItemID)
    case groundItemRemoved(GroundItemID)
    case foodAssigned(GroundItemID, to: AnimalID)
    case foodEaten(GroundItemID, by: AnimalID)
    case unlocksChanged
    case offlineSettled(OfflineSummary)
}

public enum GameError: Error, Equatable, CustomStringConvertible {
    case notEnoughCoins(required: Int, current: Int)
    case slotsFull
    case maxSlotsReached
    case unknownSpecies(String)
    case qualityNotPurchasable(Quality)
    case unknownAnimal(AnimalID)
    case unknownItem(String)
    case itemNotUnlocked(String)
    case itemNotFood(String)
    case groundItemNotFound(GroundItemID)
    case groundItemNotCollectable(GroundItemID)
    case foodGroundFull

    public var description: String {
        switch self {
        case let .notEnoughCoins(required, current):
            return "金币不足（需要 \(required)，当前 \(current)）"
        case .slotsFull:
            return "栏位已满"
        case .maxSlotsReached:
            return "栏位已达上限"
        case let .unknownSpecies(speciesID):
            return "未知动物品种 \(speciesID)"
        case let .qualityNotPurchasable(quality):
            return "\(quality.rawValue) 品质不可购买"
        case let .unknownAnimal(id):
            return "找不到动物 \(id)"
        case let .unknownItem(itemID):
            return "未知物品 \(itemID)"
        case let .itemNotUnlocked(itemID):
            return "物品 \(itemID) 尚未解锁"
        case let .itemNotFood(itemID):
            return "物品 \(itemID) 不是食物"
        case let .groundItemNotFound(id):
            return "找不到地面物品 \(id)"
        case let .groundItemNotCollectable(id):
            return "地面物品 \(id) 不能拾取"
        case .foodGroundFull:
            return "地上食物已达上限"
        }
    }
}
