import Foundation

/// 栏位规则：扩建价格只由当前栏位数推出。
public enum SlotSystem {
    public static func nextSlotPrice(config: GameConfig, state: GameState) -> Int? {
        guard state.unlockedSlots < config.maxSlots else { return nil }
        let index = state.unlockedSlots - config.slots.initial
        guard config.slots.upgradePrices.indices.contains(index) else { return nil }
        return config.slots.upgradePrices[index]
    }
}
