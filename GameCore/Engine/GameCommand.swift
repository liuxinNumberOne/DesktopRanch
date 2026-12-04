import Foundation

public enum GameCommand: Equatable {
    // 商店与栏位
    case buyAnimal(speciesID: String, quality: Quality)
    case release(AnimalID)
    case buySlot
    case setQuickFood(itemID: String)
    case clearQuickFood                       // 撤销快捷食物（快捷栏恢复空）

    // 牧场交互（GDD 3.3~3.5）
    case tapAnimal(AnimalID)                  // 收取钱袋 + 抚摸
    case dropFood(itemID: String)             // 投喂模式下点击牧场，扣钱并生成地面食物
    case dropMedicine(itemID: String)         // 商店"随机投放"药品：扣钱生成地面药，生病动物自动认领吃掉
    case useMedicine(animalID: AnimalID, itemID: String)
    case treatAllSick(itemID: String)         // 给所有生病动物连续用药直到痊愈或金币不够
    case pickUp(GroundItemID)                 // 金币划过拾取 / 便便点击清理
    case dragStep(AnimalID)                   // 拖拽期间每 0.5s 一次，从钱袋掉币

    // 设施（M3）
    case buyFacility(facilityID: String)
    case upgradeFacility(facilityID: String)

    // 装饰（M3）：购买并在牧场摆放，位置为活动区宽度百分比 0...1
    case buyDecoration(itemID: String, xPercent: Double)
    case removeDecoration(itemID: String)
    case moveDecoration(id: DecorationID, xPercent: Double)
}

public enum GameEvent: Equatable {
    case walletChanged
    case animalAdded(AnimalID)
    case animalRemoved(AnimalID)
    case animalGrewUp(AnimalID)
    case animalStatusChanged(AnimalID)        // 饱腹/健康/生病/钱袋/抚摸加成变化
    case animalPetted(AnimalID)
    case groundItemSpawned(GroundItemID)
    case groundItemRemoved(GroundItemID)
    case foodAssigned(GroundItemID, to: AnimalID)
    case foodEaten(GroundItemID, by: AnimalID)
    case unlocksChanged
    case facilityChanged(String)
    case decorationAdded(DecorationID)
    case decorationRemoved(DecorationID)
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
    case itemNotMedicine(String)
    case noSickAnimals
    case unknownFacility(String)
    case facilityAlreadyOwned(String)
    case facilityNotOwned(String)
    case facilityMaxLevel(String)
    case unknownDecoration(String)
    case decorationNotOwned(String)
    case decorationNotFound(DecorationID)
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
        case let .itemNotMedicine(itemID):
            return "物品 \(itemID) 不是药品"
        case .noSickAnimals:
            return "现在没有生病的动物"
        case let .unknownFacility(id):
            return "未知设施 \(id)"
        case let .facilityAlreadyOwned(id):
            return "已经拥有该设施 \(id)"
        case let .facilityNotOwned(id):
            return "还没有购买该设施 \(id)"
        case let .facilityMaxLevel(id):
            return "设施 \(id) 已满级"
        case let .unknownDecoration(id):
            return "未知装饰 \(id)"
        case let .decorationNotOwned(id):
            return "还没有摆放该装饰 \(id)"
        case let .decorationNotFound(id):
            return "找不到装饰 \(id)"
        case let .groundItemNotFound(id):
            return "找不到地面物品 \(id)"
        case let .groundItemNotCollectable(id):
            return "地面物品 \(id) 不能拾取"
        case .foodGroundFull:
            return "地上食物已达上限"
        }
    }
}
