import SpriteKit
import GameCore

protocol RanchSceneDelegate: AnyObject {
    func ranchScene(_ scene: RanchScene, requestedUI request: GameUIRequest)
    func ranchScene(_ scene: RanchScene, requestedFeedingWith itemID: String)
    func ranchScene(_ scene: RanchScene, didDropFood itemID: String, at point: CGPoint)
    func ranchSceneRequestedExitFeeding(_ scene: RanchScene)
    func ranchScene(_ scene: RanchScene, showToast message: String)
}

final class RanchScene: SKScene {
    enum InputMode {
        case normal
        case feeding(itemID: String)
    }

    private static let groundColor = NSColor(calibratedRed: 0.36, green: 0.65, blue: 0.32, alpha: 1)
    private static let groundEdgeColor = NSColor(calibratedRed: 0.28, green: 0.53, blue: 0.24, alpha: 1)

    weak var ranchDelegate: RanchSceneDelegate?
    private(set) var inputMode: InputMode = .normal
    private(set) var house: HouseNode?

    private let session: GameSession
    private let presenter: WorldPresenter
    private var groundNode: SKSpriteNode!
    private var groundEdgeNode: SKSpriteNode!
    private var lastUpdateTime: TimeInterval = 0
    private var lastSyncedRevision: UInt64 = .max

    var wantsFullMouseCapture: Bool {
        if case .feeding = inputMode { return true }
        return false
    }

    var feedingItemID: String? {
        if case let .feeding(itemID) = inputMode { return itemID }
        return nil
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

        groundNode = SKSpriteNode(color: Self.groundColor, size: .zero)
        groundNode.name = "ground"
        groundNode.anchorPoint = .zero
        groundNode.zPosition = -10
        addChild(groundNode)

        groundEdgeNode = SKSpriteNode(color: Self.groundEdgeColor, size: .zero)
        groundEdgeNode.name = "ground"
        groundEdgeNode.anchorPoint = .zero
        groundEdgeNode.zPosition = -9
        addChild(groundEdgeNode)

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

        guard session.stateRevision != lastSyncedRevision else { return }
        lastSyncedRevision = session.stateRevision
        let state = session.state
        presenter.sync(state: state, now: Date())

        let quickFoodName = session.config.item(id: state.quickFoodID)?.name ?? "食物"
        house?.update(wallet: state.wallet, quickFoodName: quickFoodName)
    }

    // MARK: - 输入

    override func mouseDown(with event: NSEvent) {
        let point = event.location(in: self)

        if case let .feeding(itemID) = inputMode {
            if let node = interactiveNode(at: point), let name = node.name, name.hasPrefix("ui") {
                handleUIAction(named: name)
            } else {
                ranchDelegate?.ranchScene(self, didDropFood: itemID, at: point)
            }
            return
        }

        guard let node = interactiveNode(at: point), let name = node.name else { return }
        if name == "animal", let animal = node as? AnimalNode {
            _ = session.send(.tapAnimal(animal.animalID))
            animal.reactToTap()
        } else if name == "pickup", let coin = node as? CoinNode {
            _ = session.send(.pickUp(coin.itemID))
        } else if name.hasPrefix("ui") {
            handleUIAction(named: name)
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        if wantsFullMouseCapture {
            ranchDelegate?.ranchSceneRequestedExitFeeding(self)
            return
        }
        let point = event.location(in: self)
        guard let node = interactiveNode(at: point),
              let animal = node as? AnimalNode else { return }
        ranchDelegate?.ranchScene(self, requestedUI: .showPasture(selecting: animal.animalID))
    }

    // MARK: - 供 PanelController 使用

    func setInputMode(_ mode: InputMode) {
        inputMode = mode
    }

    func pickupItemID(at point: CGPoint) -> GroundItemID? {
        presenter.pickupItemID(at: point)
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
        name == "animal" || name == "pickup" || name == "ui" || name.hasPrefix("ui.")
    }

    // MARK: - 布局

    private func layoutForCurrentSize() {
        guard groundNode != nil else { return }

        groundNode.size = CGSize(width: size.width, height: RanchLayout.groundHeight)
        groundNode.position = .zero
        groundEdgeNode.size = CGSize(width: size.width, height: RanchLayout.groundEdgeHeight)
        groundEdgeNode.position = CGPoint(x: 0, y: RanchLayout.groundHeight - RanchLayout.groundEdgeHeight)

        let houseRect = RanchLayout.houseRect(in: size)
        if let house, house.houseSize == houseRect.size {
            house.position = houseRect.origin
        } else {
            house?.removeFromParent()
            let node = HouseNode(size: houseRect.size)
            node.position = houseRect.origin
            addChild(node)
            wireHouse(node)
            house = node
        }

        presenter.layoutChanged(in: size)
    }

    private func wireHouse(_ house: HouseNode) {
        house.onToggleMenu = { [weak house] in
            guard let house else { return }
            house.setMenuExpanded(!house.menuExpanded)
        }
        house.onQuickFood = { [weak self] in
            guard let self else { return }
            self.ranchDelegate?.ranchScene(self, requestedFeedingWith: self.session.state.quickFoodID)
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
