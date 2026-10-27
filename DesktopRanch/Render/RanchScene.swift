import SpriteKit
import GameCore

protocol RanchSceneDelegate: AnyObject {
    func ranchScene(_ scene: RanchScene, requestedUI request: GameUIRequest)
    func ranchScene(_ scene: RanchScene, requestedItemModeWith itemID: String)
    func ranchScene(_ scene: RanchScene, didDropFood itemID: String, at point: CGPoint)
    func ranchScene(_ scene: RanchScene, didUseMedicine itemID: String, on animalID: AnimalID)
    func ranchScene(_ scene: RanchScene, didPlaceDecoration itemID: String, xPercent: Double)
    func ranchScene(_ scene: RanchScene, didMoveDecoration id: DecorationID, xPercent: Double)
    func ranchSceneRequestedExitItemMode(_ scene: RanchScene)
    func ranchSceneRequestedToggleCollapse(_ scene: RanchScene)
    func ranchScene(_ scene: RanchScene, showToast message: String)
}

final class RanchScene: SKScene {
    /// 投喂与用药共用"整条接管"的输入模式，区别只在左键落点做什么。
    enum InputMode {
        case normal
        case feeding(itemID: String)
        case medicine(itemID: String)
        case decorating(itemID: String)
    }

    private static let groundEdgeColor = NSColor(calibratedRed: 0.28, green: 0.53, blue: 0.24, alpha: 0.85)

    weak var ranchDelegate: RanchSceneDelegate?
    private(set) var inputMode: InputMode = .normal
    private(set) var house: HouseNode?
    /// 收起态：窗口缩到路灯大小，只保留路灯
    private(set) var isCollapsed = false
    /// 地面、动物、地面物品都挂这里，收起时一次性隐藏
    let worldRoot = SKNode()

    private let session: GameSession
    private let presenter: WorldPresenter
    private let dragController = DragController()
    /// 正在被拖动的可摆放设施（蜂巢 / 布谷屋）
    private var draggingFacility: FacilityNode?
    /// 正在被拖动的已摆放装饰；松手才写回存档位置
    private var draggingDecoration: DecorationNode?
    private var decorationDragMoved = false
    private let followController = FollowController()
    private var lampNode: LampNode?
    private var groundNode: SKSpriteNode!
    private var grassStrip: GrassStripNode!
    private var lastUpdateTime: TimeInterval = 0
    private var lastSyncedRevision: UInt64 = .max

    var wantsFullMouseCapture: Bool {
        if case .normal = inputMode { return false }
        return true
    }

    /// 中键跟随期间保持高帧率，跟手才不卡
    var isFollowing: Bool {
        followController.followedAnimalID != nil
    }

    var activeItemID: String? {
        switch inputMode {
        case .normal: return nil
        case let .feeding(itemID): return itemID
        case let .medicine(itemID): return itemID
        case let .decorating(itemID): return itemID
        }
    }

    init(size: CGSize, session: GameSession) {
        self.session = session
        presenter = WorldPresenter(session: session)
        super.init(size: size)
        scaleMode = .resizeFill
        backgroundColor = .clear
        anchorPoint = .zero
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMove(to view: SKView) {
        backgroundColor = .clear
        anchorPoint = .zero

        addChild(worldRoot)

        // 极薄泥土条，仅暗示地面；真正的草地是草叶精灵，与动物脚底同在 y=0。
        groundNode = SKSpriteNode(color: Self.groundEdgeColor, size: .zero)
        groundNode.name = "ground"
        groundNode.anchorPoint = .zero
        groundNode.zPosition = -10
        worldRoot.addChild(groundNode)

        let grass = GrassStripNode()
        worldRoot.addChild(grass)
        grassStrip = grass

        let lamp = LampNode()
        addChild(lamp)
        lampNode = lamp

        presenter.attach(to: self)
        layoutForCurrentSize()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        layoutForCurrentSize()
    }

    override func update(_ currentTime: TimeInterval) {
        let dt = lastUpdateTime == 0 ? 0 : min(currentTime - lastUpdateTime, 0.1)
        lastUpdateTime = currentTime
        presenter.tick(dt: dt)

        // 跟随必须每帧推进；状态对账才按 stateRevision 做，否则跟随会被 1s tick 限成 1Hz。
        if session.stateRevision != lastSyncedRevision {
            lastSyncedRevision = session.stateRevision
            let state = session.state
            presenter.sync(state: state, now: Date())

            let quickFoodName = session.config.item(id: state.quickFoodID)?.name ?? "食物"
            house?.update(wallet: state.wallet,
                          quickFoodName: quickFoodName,
                          quickFoodID: state.quickFoodID)
        }
        updateFollow(dt: dt)
    }

    // MARK: - 输入

    override func mouseDown(with event: NSEvent) {
        let point = event.location(in: self)
        let hit = interactiveNode(at: point)

        switch inputMode {
        case .normal:
            break
        case let .feeding(itemID):
            if let name = hit?.name, name.hasPrefix("ui") {
                handleUIAction(named: name)
            } else {
                ranchDelegate?.ranchScene(self, didDropFood: itemID, at: point)
            }
            return
        case let .medicine(itemID):
            if let name = hit?.name, name.hasPrefix("ui") {
                handleUIAction(named: name)
            } else if let animal = hit as? AnimalNode {
                ranchDelegate?.ranchScene(self, didUseMedicine: itemID, on: animal.animalID)
            }
            return
        case let .decorating(itemID):
            if let name = hit?.name, name.hasPrefix("ui") {
                handleUIAction(named: name)
            } else {
                let rect = RanchLayout.activityRect(in: size)
                let xPercent = rect.width > 0 ? Double((point.x - rect.minX) / rect.width) : 0.5
                ranchDelegate?.ranchScene(self,
                                          didPlaceDecoration: itemID,
                                          xPercent: min(max(xPercent, 0), 1))
            }
            return
        }

        // 命中点可能是容器本身，也可能是它的贴图子节点
        if let decoration = (hit as? DecorationNode) ?? (hit?.parent as? DecorationNode) {
            draggingDecoration = decoration
            decorationDragMoved = false
            presenter.beginDecorationDrag(decoration.decorationID)
            return
        }

        if let facility = (hit as? FacilityNode) ?? (hit?.parent as? FacilityNode),
           facility.isDraggable {
            draggingFacility = facility
            return
        }

        guard let node = hit, let name = node.name else { return }
        if name == "animal", let animal = node as? AnimalNode {
            // 点击要等抬起才知道是 tap 还是拖拽（GDD D5）
            dragController.beginPress(animalID: animal.animalID,
                                      at: point,
                                      now: ProcessInfo.processInfo.systemUptime,
                                      dropInterval: session.config.coins.dragDropEverySeconds)
        } else if name == "pickup", let item = node as? GroundItemNode {
            _ = session.send(.pickUp(item.itemID))
        } else if name == "ui.lamp" {
            ranchDelegate?.ranchSceneRequestedToggleCollapse(self)
        } else if name.hasPrefix("ui") {
            handleUIAction(named: name)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        let point = event.location(in: self)
        if let decoration = draggingDecoration {
            decorationDragMoved = true
            decoration.drag(toX: point.x,
                            groundY: RanchLayout.groundTop(in: size),
                            bounds: RanchLayout.activityRect(in: size))
            return
        }
        if let facility = draggingFacility {
            facility.drag(toX: point.x,
                          groundY: RanchLayout.groundTop(in: size),
                          bounds: RanchLayout.activityRect(in: size))
            return
        }
        let now = ProcessInfo.processInfo.systemUptime
        let update = dragController.updateDrag(to: point, now: now)
        guard let animalID = dragController.pressedAnimalID, dragController.isDraggingAnimal else { return }
        guard let node = presenter.animalNode(for: animalID) else { return }
        if let x = update.followX {
            node.drag(toX: clampX(x, size: size))
        }
        if update.shouldDropCoin {
            _ = session.send(.dragStep(animalID))
        }
    }

    override func mouseUp(with event: NSEvent) {
        if let decoration = draggingDecoration {
            draggingDecoration = nil
            presenter.endDecorationDrag()
            if decorationDragMoved {
                let rect = RanchLayout.activityRect(in: size)
                let xPercent = rect.width > 0 ? Double((decoration.position.x - rect.minX) / rect.width) : 0.5
                ranchDelegate?.ranchScene(self,
                                          didMoveDecoration: decoration.decorationID,
                                          xPercent: min(max(xPercent, 0), 1))
            }
            return
        }
        if draggingFacility != nil {
            draggingFacility = nil
            return
        }
        let point = event.location(in: self)
        let now = ProcessInfo.processInfo.systemUptime
        let result = dragController.endPress(at: point, now: now)

        switch result {
        case let .tap(animalID):
            if let node = presenter.animalNode(for: animalID) {
                _ = session.send(.tapAnimal(animalID))
                node.reactToTap()
            }
        case let .dragEnded(animalID):
            presenter.animalNode(for: animalID)?.endDrag()
        case .none:
            break
        }
    }

    override func otherMouseDown(with event: NSEvent) {
        guard event.buttonNumber == 2 else { return }
        let point = event.location(in: self)
        guard let animal = interactiveNode(at: point) as? AnimalNode else {
            if let current = followController.followedAnimalID {
                presenter.animalNode(for: current)?.endFollow()
            }
            followController.stop()
            return
        }
        // 从 A 切到 B 时也要让 A 退出接管，否则 A 会一直停在 isBeingManaged 状态。
        if let current = followController.followedAnimalID, current != animal.animalID {
            presenter.animalNode(for: current)?.endFollow()
        }
        let wasFollowing = followController.isFollowing(animal.animalID)
        followController.toggle(animalID: animal.animalID)
        if wasFollowing {
            animal.endFollow()
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        if wantsFullMouseCapture {
            ranchDelegate?.ranchSceneRequestedExitItemMode(self)
            return
        }
        let point = event.location(in: self)
        guard let node = interactiveNode(at: point),
              let animal = node as? AnimalNode else { return }
        ranchDelegate?.ranchScene(self, requestedUI: .showPasture(selecting: animal.animalID))
    }

    /// 中键跟随：每帧把光标 x 换算成场景坐标，交给动物节点限速跟随
    private func updateFollow(dt: TimeInterval) {
        guard let animalID = followController.followedAnimalID else { return }
        guard let node = presenter.animalNode(for: animalID) else {
            followController.stop()
            return
        }
        guard let x = mouseXInScene() else { return }
        node.follow(toX: clampX(x, size: size), dt: dt)
    }

    private func mouseXInScene() -> CGFloat? {
        guard let view, let window = view.window else { return nil }
        let windowPoint = window.convertPoint(fromScreen: NSEvent.mouseLocation)
        let viewPoint = view.convert(windowPoint, from: nil)
        return view.convert(viewPoint, to: self).x
    }

    private func clampX(_ x: CGFloat, size: CGSize) -> CGFloat {
        let rect = RanchLayout.activityRect(in: size)
        return min(max(x, rect.minX + 6), max(rect.maxX - 6, rect.minX + 6))
    }

    // MARK: - 供 PanelController 使用

    func setInputMode(_ mode: InputMode) {
        inputMode = mode
    }

    func setCleanMode(_ enabled: Bool) {
        presenter.setCleanMode(enabled)
    }

    func setAnimalScale(_ scale: CGFloat) {
        presenter.setAnimalScale(scale)
        presenter.layoutChanged(in: size)
    }

    func setCollapsed(_ collapsed: Bool) {
        guard isCollapsed != collapsed else { return }
        isCollapsed = collapsed
        worldRoot.isHidden = collapsed
        house?.isHidden = collapsed
        lampNode?.apply(collapsed: collapsed)
        layoutForCurrentSize()
    }

    func hoverCoinItemID(at point: CGPoint) -> GroundItemID? {
        presenter.hoverCoinItemID(at: point)
    }

    func prepareFoodSpawn(at point: CGPoint) {
        presenter.setPendingFoodPosition(point)
    }

    func showToast(_ message: String) {
        let point = CGPoint(x: size.width / 2, y: size.height - 18)
        ToastNode(message: message).show(in: self, at: point)
    }

    func interactiveNode(at point: CGPoint) -> SKNode? {
        var node: SKNode? = atPoint(point)
        while let current = node {
            if let name = current.name, Self.isInteractiveName(name) {
                return current
            }
            node = current.parent
        }
        return nil
    }

    private static func isInteractiveName(_ name: String) -> Bool {
        name == "animal" || name == "pickup" || name == "facility" || name == "decoration"
            || name == "ui" || name.hasPrefix("ui.")
    }

    // MARK: - 布局

    private func layoutForCurrentSize() {
        guard groundNode != nil else { return }

        let scale = RanchLayout.scale(in: size)
        groundNode.size = CGSize(width: size.width, height: RanchLayout.soilHeight(in: size))
        groundNode.position = .zero
        grassStrip?.relayout(width: size.width, scale: scale)
        grassStrip?.isHidden = isCollapsed

        if let lamp = lampNode {
            if isCollapsed {
                lamp.position = CGPoint(x: size.width / 2, y: size.height * 0.35)
            } else {
                lamp.setScale(scale)
                lamp.position = CGPoint(x: RanchLayout.lampWidth * scale / 2 + 2 * scale, y: 0)
            }
        }

        guard !isCollapsed else {
            house?.isHidden = true
            return
        }
        house?.isHidden = false

        // 小屋按基准尺寸建一次，整体 setScale 跟随牧场高度；不重建节点，避免菜单状态丢失
        let houseRect = RanchLayout.houseRect(in: size)
        let house = house ?? {
            let node = HouseNode(size: CGSize(width: RanchLayout.houseWidth,
                                              height: RanchLayout.houseBaseHeight))
            wireHouse(node)
            addChild(node)
            self.house = node
            return node
        }()
        house.position = houseRect.origin
        house.setScale(scale)

        presenter.layoutChanged(in: size)
    }

    private func wireHouse(_ house: HouseNode) {
        house.onToggleMenu = { [weak house] in
            guard let house else { return }
            house.setMenuExpanded(!house.menuExpanded)
        }
        house.onQuickFood = { [weak self] in
            guard let self else { return }
            self.ranchDelegate?.ranchScene(self, requestedItemModeWith: self.session.state.quickFoodID)
        }
        house.onShop = { [weak self] in
            guard let self else { return }
            self.ranchDelegate?.ranchScene(self, requestedUI: .showShop)
        }
        house.onPasture = { [weak self] in
            guard let self else { return }
            self.ranchDelegate?.ranchScene(self, requestedUI: .showPasture(selecting: nil))
        }
        house.onSettings = { [weak self] in
            guard let self else { return }
            self.ranchDelegate?.ranchScene(self, requestedUI: .showSettings)
        }
    }

    private func handleUIAction(named name: String) {
        switch name {
        case "ui.house.toggle":
            house?.onToggleMenu?()
        case "ui.quickfood":
            house?.onQuickFood?()
        case "ui.shop":
            house?.setMenuExpanded(false)
            house?.onShop?()
        case "ui.pasture":
            house?.setMenuExpanded(false)
            house?.onPasture?()
        case "ui.settings":
            house?.setMenuExpanded(false)
            house?.onSettings?()
        default:
            break
        }
    }
}
