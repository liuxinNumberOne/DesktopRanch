import Foundation

/// 解锁规则：由"累计养成成年数"推出可用物品。派生值不存储，一律现算。
public enum UnlockSystem {
    public static func unlockedItemIDs(config: GameConfig, adultsRaised: Int) -> [String] {
        config.items
            .filter { $0.enabled && adultsRaised >= $0.unlockAdults }
            .map(\.id)
    }

    public static func isItemUnlocked(_ item: GameConfig.Item, state: GameState) -> Bool {
        state.adultsRaised >= item.unlockAdults
    }
}
