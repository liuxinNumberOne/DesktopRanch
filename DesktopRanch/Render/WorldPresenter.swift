import SpriteKit
import GameCore

/// 状态快照 → 节点对账。动物/地面物品按 id 增删改；动物行为状态留在节点内部。
final class WorldPresenter {
    private let session: GameSession
    private weak var scene: RanchScene?
    private var animalNodes: [AnimalID: AnimalNode] = [:]
    private var animalScale: CGFloat = 1
    private var isCleanMode = false
    private var itemNodes: [GroundItemID: SKNode] = [:]
    private var pendingFoodPosition: CGPoint?

    init(session: GameSession) {
        self.session = session
    }

    func attach(to scene: RanchScene) {
        self.scene = scene
    }

    /// 纯净模式：隐藏地面金币/食物/便便与头顶状态气泡（动物本身保留）
    func setCleanMode(_ enabled: Bool) {
        isCleanMode = enabled
        for node in itemNodes.values {
            node.isHidden = enabled
        }
    }

    /// 设置里的动物大小：立即套用到已存在的节点，新建节点也用它
    func setAnimalScale(_ scale: CGFloat) {
        animalScale = scale
        for node in animalNodes.values {
            node.applyDisplayScale(scale)
        }
    }

    func setPendingFoodPosition(_ point: CGPoint) {
        pendingFoodPosition = point
    }

    /// 窗口尺寸变化时重排所有动物（不要每帧调，否则会覆盖跳跃/走动动作的位置）。
    func layoutChanged(in size: CGSize) {
        let bounds = RanchLayout.activityRect(in: size)
        let groundY = RanchLayout.groundTop(in: size)
        for node in animalNodes.values {
            node.layout(groundY: groundY, bounds: bounds)
        }
    }

    func animalNode(for id: AnimalID) -> AnimalNode? {
        animalNodes[id]
    }

    func itemPosition(for id: GroundItemID) -> CGPoint? {
        itemNodes[id]?.position
    }

    /// 只有金币走"划过即拾取"；便便需要点击清理（GDD 3.5），不在悬停时触发。
    func hoverCoinItemID(at point: CGPoint) -> GroundItemID? {
        guard let scene, !scene.isCollapsed else { return nil }
        for node in scene.nodes(at: point) {
            if let coin = node as? CoinNode {
                return coin.itemID
            }
        }
        return nil
    }

    func sync(state: GameState, now: Date) {
        guard let scene else { return }
        let bounds = RanchLayout.activityRect(in: scene.size)
        let groundY = RanchLayout.groundTop(in: scene.size)

        syncAnimals(state: state, bounds: bounds, groundY: groundY, now: now)
        syncItems(state: state, bounds: bounds, groundY: groundY)
    }

    /// 行为计时每帧推进；节点对账只在 GameSession.stateRevision 变化时做。
    func tick(dt: TimeInterval) {
        for node in animalNodes.values {
            node.tick(dt: dt)
        }
    }

    private func syncAnimals(state: GameState, bounds: CGRect, groundY: CGFloat, now: Date) {
        guard let scene else { return }
        let alive = Set(state.animals.map(\.id))
        for (id, node) in animalNodes where !alive.contains(id) {
            node.removeFromParent()
            animalNodes.removeValue(forKey: id)
        }

        for animal in state.animals {
            guard let species = session.config.animal(id: animal.speciesID) else { continue }
            let adult = session.engine.isAdult(animal)
            let node: AnimalNode
            if let existing = animalNodes[animal.id] {
                node = existing
            } else {
                let startX = CGFloat.random(in: (bounds.minX + 12)...max(bounds.maxX - 12, bounds.minX + 12))
                let startPosition = CGPoint(x: startX, y: groundY + CGFloat(species.babyPixels * 3) / 2)
                node = AnimalNode(animal: animal,
                                  species: species,
                                  isAdult: adult,
                                  startPosition: startPosition,
                                  displayScale: animalScale)
                node.layout(groundY: groundY, bounds: bounds)
                animalNodes[animal.id] = node
                scene.worldRoot.addChild(node)
            }

            let bubble = bubbleText(for: animal)
            let foodPosition = assignedFoodPosition(for: animal, state: state)
            node.applyState(isAdult: adult,
                            bubbleText: bubble?.text,
                            bubbleColor: bubble?.color ?? .white,
                            foodPosition: foodPosition,
                            isSick: session.engine.isSick(animal))
        }
    }

    private func syncItems(state: GameState, bounds: CGRect, groundY: CGFloat) {
        guard let scene else { return }
        let alive = Set(state.groundItems.map(\.id))
        for (id, node) in itemNodes where !alive.contains(id) {
            node.removeFromParent()
            itemNodes.removeValue(forKey: id)
        }

        for item in state.groundItems where itemNodes[item.id] == nil {
            let node = makeNode(for: item, bounds: bounds, groundY: groundY)
            node.isHidden = isCleanMode
            itemNodes[item.id] = node
            scene.worldRoot.addChild(node)
        }
    }

    private func makeNode(for item: GroundItem, bounds: CGRect, groundY: CGFloat) -> SKNode {
        switch item.kind {
        case let .coin(value):
            let coin = CoinNode(itemID: item.id, value: value)
            let x = CGFloat.random(in: (bounds.minX + 10)...max(bounds.maxX - 10, bounds.minX + 10))
            coin.position = CGPoint(x: x.rounded(), y: groundY + 12)
            coin.run(.sequence([
                .moveBy(x: 0, y: 16, duration: 0),
                .moveBy(x: 0, y: -16, duration: 0.18),
            ]))
            return coin

        case let .food(itemID, _, _):
            let color = Self.foodColor(for: itemID)
            let food = FoodNode(itemID: item.id, foodItemID: itemID, fallbackColor: color)
            let point = pendingFoodPosition ?? CGPoint(x: CGFloat.random(in: bounds.minX...max(bounds.maxX, bounds.minX + 1)),
                                                      y: groundY + 10)
            pendingFoodPosition = nil
            food.position = CGPoint(x: point.x.rounded(), y: (groundY + 10).rounded())
            return food

        case .poop:
            let poop = PoopNode(itemID: item.id)
            poop.position = CGPoint(x: CGFloat.random(in: bounds.minX...max(bounds.maxX, bounds.minX + 1)).rounded(),
                                    y: (groundY + 6).rounded())
            return poop
        }
    }

    private func assignedFoodPosition(for animal: AnimalState, state: GameState) -> CGPoint? {
        for item in state.groundItems {
            if case let .food(_, assignedTo, _) = item.kind, assignedTo == animal.id {
                return itemPosition(for: item.id)
            }
        }
        return nil
    }

    private func bubbleText(for animal: AnimalState) -> (text: String, color: NSColor)? {
        guard !isCleanMode else { return nil }
        if session.engine.isSick(animal) {
            return ("难受", .systemRed)
        }
        let capacity = session.engine.bagCapacity(for: animal)
        let threshold = Double(capacity) * session.config.coins.bagIconAtPercent / 100
        if capacity > 0, Double(animal.storedCoins) >= threshold {
            return ("💰", .white)
        }
        if animal.fullness < session.config.fullness.hungryBelow {
            return ("饿了", .systemOrange)
        }
        return nil
    }

    private static func foodColor(for itemID: String) -> NSColor {
        switch itemID {
        case "carrot": return .systemOrange
        case "alfalfa": return .systemGreen
        case "apple": return .systemRed
        case "honey_cake": return .systemYellow
        default: return .systemGreen
        }
    }
}
