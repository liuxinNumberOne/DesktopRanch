import SpriteKit

/// 魔法扫帚：像动物一样在牧场里走动打扫，左右摆动、底部扬起白色灰尘。
/// 纯表现层行为（位置/朝向不存档），规则层的定时清便是 FacilitySystem 负责的。
final class BroomNode: SKSpriteNode {
    private enum Behavior {
        case idle(TimeInterval)
        case wandering
    }

    private var behavior: Behavior = .idle(1.2)
    private var facing: CGFloat = 1
    private var groundY: CGFloat = 0
    private var bounds: CGRect = .zero
    private var dustCountdown: TimeInterval = 0
    private var frames: [SKTexture] = []
    private var sweepSound = false

    private static let walkSpeed: CGFloat = 22
    private static let frameDuration: TimeInterval = 0.16
    private static let dustInterval: TimeInterval = 0.38

    init(height: CGFloat) {
        let textures = (0..<4).compactMap { SpriteCatalog.ui("broom_walk_\($0)") }
        frames = textures
        if let first = textures.first {
            let aspect = first.size().width / max(first.size().height, 1)
            let width = max((height * aspect).rounded(), 4)
            super.init(texture: first, color: .clear, size: CGSize(width: width, height: height))
            runWalkAnimation()
        } else {
            super.init(texture: nil, color: .brown, size: CGSize(width: height / 2, height: height))
        }
        name = "broom"
        zPosition = 8
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func place(groundY: CGFloat, bounds: CGRect, startX: CGFloat) {
        self.groundY = groundY
        self.bounds = bounds
        position = CGPoint(x: startX.rounded(), y: (groundY + size.height / 2).rounded())
    }

    func layout(groundY: CGFloat, bounds: CGRect) {
        self.groundY = groundY
        self.bounds = bounds
        position.y = (groundY + size.height / 2).rounded()
        position.x = clampX(position.x)
    }

    func update(dt: TimeInterval) {
        switch behavior {
        case let .idle(remaining):
            let left = remaining - dt
            if left > 0 {
                behavior = .idle(left)
            } else {
                startWandering()
            }
        case .wandering:
            move(dt: dt)
        }
    }

    // MARK: - 行为

    private func startWandering() {
        let half = size.width / 2
        let lower = bounds.minX + half
        let upper = max(bounds.maxX - half, lower)
        guard upper - lower > 4 else {
            behavior = .idle(2)
            return
        }
        let targetX = CGFloat.random(in: lower...upper)
        guard abs(targetX - position.x) > 6 else {
            behavior = .idle(TimeInterval.random(in: 1.2...2.6))
            return
        }
        behavior = .wandering
        facing = targetX > position.x ? 1 : -1
        xScale = facing
    }

    private func move(dt: TimeInterval) {
        let half = size.width / 2
        let step = Self.walkSpeed * CGFloat(dt)
        position.x = clampX(position.x + facing * step)
        if position.x <= bounds.minX + half + 0.5 || position.x >= bounds.maxX - half - 0.5 {
            behavior = .idle(TimeInterval.random(in: 1.2...2.6))
            return
        }
        dustCountdown -= dt
        if dustCountdown <= 0 {
            dustCountdown = Self.dustInterval
            spawnDust()
        }
    }

    private func clampX(_ x: CGFloat) -> CGFloat {
        let half = size.width / 2
        let lower = bounds.minX + half
        let upper = max(bounds.maxX - half, lower)
        return min(max(x, lower), upper)
    }

    private func runWalkAnimation() {
        guard frames.count > 1 else { return }
        let animate = SKAction.repeatForever(.animate(with: frames, timePerFrame: Self.frameDuration))
        run(animate, withKey: "sweep")
    }

    /// 扫帚底部扬起的小白尘：升起来 + 淡出，加在父节点上以免跟随扫帚缩放
    private func spawnDust() {
        guard let parent else { return }
        let dust = SKSpriteNode(color: NSColor(calibratedWhite: 1, alpha: 0.9),
                                size: CGSize(width: 4, height: 4))
        dust.zPosition = 30
        dust.position = CGPoint(x: position.x + facing * CGFloat.random(in: -5...5),
                                y: groundY + CGFloat.random(in: 1...4))
        parent.addChild(dust)
        dust.run(.sequence([
            .group([
                .moveBy(x: CGFloat.random(in: -6...6), y: 9, duration: 0.55),
                .fadeOut(withDuration: 0.55),
                .scale(to: 2.2, duration: 0.55),
            ]),
            .removeFromParent(),
        ]))
    }
}
