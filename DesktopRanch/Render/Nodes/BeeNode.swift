import SpriteKit

/// 蜂巢放出的蜜蜂：在牧场上方飞，优先飞向地面金币再hover，翅膀持续扇动。
/// 只做表现；金币实际由 FacilitySystem 的蜂巢定时结算扣除。
final class BeeNode: SKSpriteNode {
    private enum State {
        case flying(CGPoint)
        case hovering(TimeInterval)
    }

    private var state: State = .hovering(0)
    private var facing: CGFloat = 1
    private var bounds: CGRect = .zero
    private var altitudeRange: ClosedRange<CGFloat> = 30...80
    private var hoverPhase: CGFloat = 0

    private static let speed: CGFloat = 34

    init(size: CGFloat) {
        let frames = ["bee_fly_0", "bee_fly_1"].compactMap { SpriteCatalog.ui($0) }
        if let first = frames.first {
            let aspect = first.size().width / max(first.size().height, 1)
            super.init(texture: first, color: .clear,
                       size: CGSize(width: (size * aspect).rounded(), height: size))
            if frames.count > 1 {
                run(.repeatForever(.animate(with: frames, timePerFrame: 0.08)), withKey: "flap")
            }
        } else {
            super.init(texture: nil, color: .yellow, size: CGSize(width: size, height: size))
        }
        name = "bee"
        zPosition = 18
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(bounds: CGRect, altitudeRange: ClosedRange<CGFloat>, start: CGPoint) {
        self.bounds = bounds
        self.altitudeRange = altitudeRange
        position = start
        state = .hovering(TimeInterval.random(in: 0...1.2))
    }

    /// coinPoint 为当前地面上任意一枚金币的位置；有就飞过去"捡"
    func update(dt: TimeInterval, coinPoint: CGPoint?) {
        hoverPhase += CGFloat(dt) * 3.2
        position.y += sin(hoverPhase) * 0.35

        switch state {
        case let .hovering(remaining):
            let left = remaining - dt
            if left > 0 {
                state = .hovering(left)
            } else {
                state = .flying(nextTarget(coinPoint: coinPoint))
            }
        case let .flying(target):
            let dx = target.x - position.x
            let dy = target.y - position.y
            let distance = max(sqrt(dx * dx + dy * dy), 0.001)
            let step = Self.speed * CGFloat(dt)
            if distance <= step {
                position = target
                state = .hovering(TimeInterval.random(in: 0.35...0.9))
            } else {
                position.x += dx / distance * step
                position.y += dy / distance * step
                if abs(dx) > 0.5 {
                    facing = dx > 0 ? 1 : -1
                    xScale = facing
                }
            }
        }
    }

    private func nextTarget(coinPoint: CGPoint?) -> CGPoint {
        if let coinPoint, Bool.random() {
            // 飞向金币时略微抬高一点，落到金币正上方
            return CGPoint(x: coinPoint.x, y: min(coinPoint.y + 10, altitudeRange.upperBound))
        }
        let x = CGFloat.random(in: bounds.minX...max(bounds.maxX, bounds.minX + 1))
        let y = CGFloat.random(in: altitudeRange)
        return CGPoint(x: x, y: y)
    }
}
