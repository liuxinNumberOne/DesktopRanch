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
    private var facilityNodes: [String: FacilityNode] = [:]
    private var decorationNodes: [DecorationID: DecorationNode] = [:]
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
        layoutDecorations(in: size)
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
        syncFacilities(state: state, bounds: bounds, groundY: groundY)
        syncDecorations(state: state,
                        bounds: bounds,
                        groundY: groundY,
                        scale: RanchLayout.scale(in: scene.size))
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

    /// 设施按 id 排序后固定排在地面几处，动物从前面走过（GDD 3.8）
    private func syncFacilities(state: GameState, bounds: CGRect, groundY: CGFloat) {
        guard let scene else { return }
        let owned = state.facilities.keys.sorted()
        for (id, node) in facilityNodes where !owned.contains(id) {
            node.removeFromParent()
            facilityNodes.removeValue(forKey: id)
        }

        let size = CGFloat(16) * PixelScale.unit
        for (index, id) in owned.enumerated() {
            let node: FacilityNode
            if let existing = facilityNodes[id] {
                node = existing
            } else {
                node = FacilityNode(facilityID: id, displaySize: size)
                facilityNodes[id] = node
                scene.worldRoot.addChild(node)
            }
            node.apply(level: state.facilities[id]?.level ?? 1)
            let fraction = 0.2 + 0.18 * CGFloat(index)
            let x = bounds.minX + bounds.width * min(fraction, 0.85)
            node.place(groundY: groundY, x: x)
        }
    }

    /// 装饰按活动区宽度百分比落位；窗口宽度/高度变化后仍跟随。
    private func syncDecorations(state: GameState, bounds: CGRect, groundY: CGFloat, scale: CGFloat) {
        guard let scene else { return }
        let alive = Set(state.decorations.map(\.id))
        for (id, node) in decorationNodes where !alive.contains(id) {
            node.removeFromParent()
            decorationNodes.removeValue(forKey: id)
        }

        for decoration in state.decorations {
            guard let spec = session.config.decoration(id: decoration.itemID) else { continue }
            let node: DecorationNode
            if let existing = decorationNodes[decoration.id] {
                node = existing
            } else {
                node = DecorationNode(decoration: decoration, spec: spec, displayScale: scale)
                decorationNodes[decoration.id] = node
                scene.worldRoot.addChild(node)
            }
            node.applyDisplayScale(scale)
            node.place(groundY: groundY,
                       x: bounds.minX + bounds.width * CGFloat(decoration.xPercent))
        }
    }

    private func layoutDecorations(in size: CGSize) {
        let bounds = RanchLayout.activityRect(in: size)
        let groundY = RanchLayout.groundTop(in: size)
        let scale = RanchLayout.scale(in: size)
        for decoration in session.state.decorations {
            guard let node = decorationNodes[decoration.id] else { continue }
            node.applyDisplayScale(scale)
            node.place(groundY: groundY,
                       x: bounds.minX + bounds.width * CGFloat(decoration.xPercent))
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
