import SpriteKit

final class RanchScene: SKScene {
    private static let groundHeight: CGFloat = 3 * PixelScale.unit
    private static let groundEdgeHeight: CGFloat = PixelScale.unit

    private var animal: AnimalNode!
    private var lastUpdateTime: TimeInterval = 0

    private var walkableRect: CGRect {
        CGRect(x: 20, y: 0, width: max(size.width - 40, 0), height: size.height)
    }

    override func didMove(to view: SKView) {
        backgroundColor = .clear
        anchorPoint = .zero

        let grass = SKSpriteNode(color: NSColor(calibratedRed: 0.36, green: 0.65, blue: 0.32, alpha: 1),
                                 size: CGSize(width: size.width, height: Self.groundHeight))
        grass.name = "ground"
        grass.anchorPoint = .zero
        grass.position = .zero
        grass.zPosition = -10
        addChild(grass)

        let grassEdge = SKSpriteNode(color: NSColor(calibratedRed: 0.28, green: 0.53, blue: 0.24, alpha: 1),
                                     size: CGSize(width: size.width, height: Self.groundEdgeHeight))
        grassEdge.name = "ground"
        grassEdge.anchorPoint = .zero
        grassEdge.position = CGPoint(x: 0, y: Self.groundHeight - Self.groundEdgeHeight)
        grassEdge.zPosition = -9
        addChild(grassEdge)

        animal = AnimalNode()
        animal.position = CGPoint(x: size.width / 2,
                                  y: Self.groundHeight + animal.size.height / 2)
        addChild(animal)
    }

    override func update(_ currentTime: TimeInterval) {
        let dt = lastUpdateTime == 0 ? 0 : min(currentTime - lastUpdateTime, 0.1)
        lastUpdateTime = currentTime
        animal.advance(dt: dt, in: walkableRect)
    }

    override func mouseDown(with event: NSEvent) {
        let point = event.location(in: self)
        if animal.contains(point) {
            animal.reactToTap()
        }
    }

    func interactiveNode(at point: CGPoint) -> SKNode? {
        var node: SKNode? = atPoint(point)
        while let current = node {
            if current === animal || current.name == "ui" {
                return current
            }
            node = current.parent
        }
        return nil
    }
}
