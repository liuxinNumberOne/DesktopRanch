import SpriteKit

final class RanchScene: SKScene {
    private static let groundHeight: CGFloat = 3 * PixelScale.unit
    private static let groundEdgeHeight: CGFloat = PixelScale.unit
    private static let groundColor = NSColor(calibratedRed: 0.36, green: 0.65, blue: 0.32, alpha: 1)
    private static let groundEdgeColor = NSColor(calibratedRed: 0.28, green: 0.53, blue: 0.24, alpha: 1)
    private static let animalMargin: CGFloat = 20

    /// 可交互节点按名字判定，不按实例引用：新增可点元素命名 animal/ui/pickup 即可。
    private static let interactiveNames: Set<String> = ["animal", "ui", "pickup"]

    /// M0 占位：三只不同颜色的方块用于验证多实体穿透；M1 起由 WorldPresenter 按状态创建。
    private static let placeholders: [(color: NSColor, pixelSize: Int, direction: CGFloat)] = [
        (.systemOrange, 9, 1),
        (.systemTeal, 8, -1),
        (.systemPurple, 10, 1),
    ]

    private var animals: [AnimalNode] = []
    private var groundNode: SKSpriteNode!
    private var groundEdgeNode: SKSpriteNode!
    private var lastUpdateTime: TimeInterval = 0
    private var hasPlacedAnimals = false

    private var walkableRect: CGRect {
        let width = max(size.width - Self.animalMargin * 2, 0)
        return CGRect(x: Self.animalMargin, y: 0, width: width, height: size.height)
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

        animals = Self.placeholders.map {
            AnimalNode(color: $0.color, pixelSize: $0.pixelSize, direction: $0.direction)
        }
        animals.forEach { addChild($0) }

        layoutForCurrentSize()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        layoutForCurrentSize()
    }

    override func update(_ currentTime: TimeInterval) {
        let dt = lastUpdateTime == 0 ? 0 : min(currentTime - lastUpdateTime, 0.1)
        lastUpdateTime = currentTime
        let bounds = walkableRect
        animals.forEach { $0.advance(dt: dt, in: bounds) }
    }

    override func mouseDown(with event: NSEvent) {
        guard let animal = interactiveNode(at: event.location(in: self)) as? AnimalNode else { return }
        animal.reactToTap()
    }

    func interactiveNode(at point: CGPoint) -> SKNode? {
        var node: SKNode? = atPoint(point)
        while let current = node {
            if let name = current.name, Self.interactiveNames.contains(name) {
                return current
            }
            node = current.parent
        }
        return nil
    }

    /// 首帧把占位动物均匀铺开，之后只做夹取，避免窗口尺寸变化时动物瞬移。
    private func layoutForCurrentSize() {
        guard groundNode != nil else { return }

        groundNode.size = CGSize(width: size.width, height: Self.groundHeight)
        groundNode.position = .zero
        groundEdgeNode.size = CGSize(width: size.width, height: Self.groundEdgeHeight)
        groundEdgeNode.position = CGPoint(x: 0, y: Self.groundHeight - Self.groundEdgeHeight)

        let bounds = walkableRect
        let usableMaxX = max(bounds.maxX, bounds.minX)
        for (index, animal) in animals.enumerated() {
            if !hasPlacedAnimals {
                let fraction = CGFloat(index + 1) / CGFloat(animals.count + 1)
                animal.position.x = bounds.minX + bounds.width * fraction
            }
            let x = min(max(animal.position.x, bounds.minX), usableMaxX)
            let y = Self.groundHeight + animal.size.height / 2
            animal.position = CGPoint(x: x.rounded(), y: y.rounded())
        }
        hasPlacedAnimals = true
    }
}
