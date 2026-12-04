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
    private var broomNode: BroomNode?
    private var beeNodes: [BeeNode] = []
    private var beeBounds: CGRect = .null
    private var beeAltitude: ClosedRange<CGFloat> = 0...0
    /// 已经摆过初始位置的设施；用户拖动后不再被状态同步覆盖
    private var placedFacilityIDs: Set<String> = []
    private var decorationNodes: [DecorationID: DecorationNode] = [:]
    /// 拖动中的装饰：对账时跳过它，免得 1s tick 把节点拉回旧位置
    private var draggingDecorationID: DecorationID?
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

    /// 拖动装饰期间暂停该节点的位置对账，松手后由新位置写入状态
    func beginDecorationDrag(_ id: DecorationID) {
        draggingDecorationID = id
    }

    func endDecorationDrag() {
        draggingDecorationID = nil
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
        broomNode?.update(dt: dt)
        updateBees(dt: dt)
    }

    /// 蜜蜂数量跟随蜂巢等级；有地面金币时优先飞向金币，有花朵装饰时按概率探花/落花
    private func updateBees(dt: TimeInterval) {
        guard !beeNodes.isEmpty else { return }
        let coinPoint = firstCoinPosition()
        let flowerPoints = decorationNodes.values
            .filter { $0.itemID == "flower" }
            .map { CGPoint(x: $0.position.x, y: $0.position.y + $0.size.height) }
        for bee in beeNodes {
            bee.update(dt: dt, coinPoint: coinPoint, flowerPoints: flowerPoints)
        }
    }

    private func firstCoinPosition() -> CGPoint? {
        for (_, node) in itemNodes where node is CoinNode {
            return node.position
        }
        return nil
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
                // 喜竹（大熊猫）：注入竹林装饰的实时 x 坐标
                node.bambooXs = { [weak self] in
                    self?.decorationNodes.values
                        .filter { $0.itemID == "fence" || $0.itemID == "sign" }
                        .map(\.position.x) ?? []
                }
                // 喜史莱姆（乌龟）：注入所有史莱姆的实时 x，好追最近的史莱姆
                node.slimeXs = { [weak self] in
                    self?.animalNodes.values
                        .filter { $0.speciesID == "slime" }
                        .map(\.position.x) ?? []
                }
                // 胆小（史莱姆）：注入"正在碰到自己的其他物种动物"检测（包围盒各外扩 4pt 视为碰到）
                node.touchingThreat = { [weak self, weak node] in
                    guard let self, let node else { return nil }
                    let hitbox = node.frame.insetBy(dx: -4, dy: -4)
                    for other in self.animalNodes.values where other !== node {
                        guard other.speciesID != "slime" else { continue }
                        if other.frame.insetBy(dx: -4, dy: -4).intersects(hitbox) {
                            return other.position.x
                        }
                    }
                    return nil
                }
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
            placedFacilityIDs.remove(id)
        }
        if let broom = broomNode, !owned.contains("broom") {
            broom.removeFromParent()
            broomNode = nil
            placedFacilityIDs.remove("broom")
        }

        // 布谷屋与蜂巢：可拖动；蜂巢（枯树挂蜂巢）与布谷屋放大一倍，扫帚单独走 0.8 倍
        let size = CGFloat(16) * PixelScale.unit * 0.5
        let displaySize: (String) -> CGFloat = { $0 == "beehive" || $0 == "cuckoo" ? size * 2 : size }
        var staticIndex = 0
        for id in owned where id != "broom" {
            let node: FacilityNode
            if let existing = facilityNodes[id] {
                node = existing
            } else {
                node = FacilityNode(facilityID: id, displaySize: displaySize(id), isDraggable: true)
                facilityNodes[id] = node
                scene.worldRoot.addChild(node)
            }

            if !placedFacilityIDs.contains(id) {
                let fraction = 0.2 + 0.2 * CGFloat(staticIndex)
                node.place(groundY: groundY, x: bounds.minX + bounds.width * min(fraction, 0.85))
                placedFacilityIDs.insert(id)
            } else {
                node.drag(toX: node.position.x, groundY: groundY, bounds: bounds)
            }
            staticIndex += 1
        }

        syncBees(state: state, bounds: bounds, groundY: groundY)

        // 魔法扫帚：走动打扫的表现层节点（0.8 倍避免比蜂巢/布谷屋抢眼）
        if owned.contains("broom") {
            let height = CGFloat(26) * PixelScale.unit * 0.5 * 0.8
            if broomNode == nil {
                let broom = BroomNode(height: height)
                broomNode = broom
                scene.worldRoot.addChild(broom)
            }
            if !placedFacilityIDs.contains("broom") {
                broomNode?.place(groundY: groundY, bounds: bounds, startX: bounds.minX + bounds.width * 0.5)
                placedFacilityIDs.insert("broom")
            } else {
                broomNode?.layout(groundY: groundY, bounds: bounds)
            }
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
            guard decoration.id != draggingDecorationID else { continue }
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
            guard decoration.id != draggingDecorationID else { continue }
            guard let node = decorationNodes[decoration.id] else { continue }
            node.applyDisplayScale(scale)
            node.place(groundY: groundY,
                       x: bounds.minX + bounds.width * CGFloat(decoration.xPercent))
        }
    }

    /// 蜜蜂数量 = 蜂巢当前等级的 beeCounts；未购买蜂巢时为 0
    private func syncBees(state: GameState, bounds: CGRect, groundY: CGFloat) {
        guard let scene else { return }
        let level = state.facilities["beehive"]?.level ?? 0
        let spec = session.config.facility(id: "beehive")
        let desired = level > 0 ? (spec?.beeCount(level: level) ?? 0) : 0

        while beeNodes.count > desired {
            beeNodes.removeLast().removeFromParent()
        }

        // 蜜蜂只有上一版一半大小
        let size = CGFloat(7) * PixelScale.unit / 2
        let altitude = (groundY + 26)...(groundY + max(scene.size.height * 0.55, 40))
        while beeNodes.count < desired {
            let bee = BeeNode(size: size)
            let start = CGPoint(x: CGFloat.random(in: bounds.minX...max(bounds.maxX, bounds.minX + 1)),
                                y: CGFloat.random(in: altitude))
            bee.configure(bounds: bounds, altitudeRange: altitude, start: start)
            scene.worldRoot.addChild(bee)
            beeNodes.append(bee)
        }

        // 只在牧场尺寸/高度变化时更新飞行范围，避免每秒重置蜜蜂状态
        if beeBounds != bounds || beeAltitude != altitude {
            beeBounds = bounds
            beeAltitude = altitude
            for bee in beeNodes {
                bee.configure(bounds: bounds, altitudeRange: altitude, start: bee.position)
            }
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

        case let .medicine(itemID, _, _):
            let node = FoodNode(itemID: item.id, foodItemID: itemID, fallbackColor: .systemPink, iconName: "medicine")
            node.position = CGPoint(x: CGFloat.random(in: bounds.minX...max(bounds.maxX, bounds.minX + 1)).rounded(),
                                    y: (groundY + 10).rounded())
            return node

        case .poop:
            let poop = PoopNode(itemID: item.id)
            poop.position = CGPoint(x: CGFloat.random(in: bounds.minX...max(bounds.maxX, bounds.minX + 1)).rounded(),
                                    y: (groundY + 6).rounded())
            return poop
        }
    }

    private func assignedFoodPosition(for animal: AnimalState, state: GameState) -> CGPoint? {
        for item in state.groundItems {
            switch item.kind {
            case let .food(_, assignedTo, _), let .medicine(_, assignedTo, _):
                if assignedTo == animal.id {
                    return itemPosition(for: item.id)
                }
            case .coin, .poop:
                break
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
