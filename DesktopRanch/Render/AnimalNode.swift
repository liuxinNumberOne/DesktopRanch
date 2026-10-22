import SpriteKit

/// M0 占位宠物：纯色方块。M2 起替换为像素素材 + 状态机驱动动画。
final class AnimalNode: SKSpriteNode {
    private let walkSpeed: CGFloat = 46
    private var direction: CGFloat

    init(color: NSColor, pixelSize: Int, direction: CGFloat) {
        self.direction = direction
        let texture = PixelScale.placeholderTexture(color: color, pixelSize: pixelSize)
        let side = CGFloat(pixelSize) * PixelScale.unit
        super.init(texture: texture, color: .clear, size: CGSize(width: side, height: side))
        name = "animal"
        xScale = direction
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func advance(dt: TimeInterval, in bounds: CGRect) {
        guard !hasActions() else { return }
        position.x += direction * walkSpeed * CGFloat(dt)
        if position.x < bounds.minX {
            position.x = bounds.minX
            direction = 1
            xScale = 1
        } else if position.x > bounds.maxX {
            position.x = bounds.maxX
            direction = -1
            xScale = -1
        }
    }

    func reactToTap() {
        removeAction(forKey: "jump")
        let up = SKAction.moveBy(x: 0, y: 18, duration: 0.15)
        up.timingMode = .easeOut
        let down = SKAction.moveBy(x: 0, y: -18, duration: 0.15)
        down.timingMode = .easeIn
        run(.sequence([up, down]), withKey: "jump")
    }
}
