import SpriteKit

/// 蜂巢放出的蜜蜂：默认自由飞翔（偶尔顺路扑向金币），有花时 10% 概率飞向花朵、
/// 5% 概率落在花上停 2 秒，翅膀持续扇动。只做表现；金币实际由 FacilitySystem 的蜂巢定时结算扣除。
final class BeeNode: SKSpriteNode {
    private enum State {
        case flying(CGPoint, restOnArrive: Bool)
        case hovering(TimeInterval)
        /// 停在花上不动（仅小幅浮动），时间到继续飞
        case resting(TimeInterval)
    }

    private var state: State = .hovering(0)
    private var facing: CGFloat = 1
    private var bounds: CGRect = .zero
    private var altitudeRange: ClosedRange<CGFloat> = 30...80
    private var hoverPhase: CGFloat = 0

    private static let speed: CGFloat = 34
    /// 决策概率：5% 落花停留 + 10% 飞向花（不停）= 15% 与花互动
    private static let restOnFlowerChance: Double = 0.05
    private static let visitFlowerChance: Double = 0.15
    private static let restDuration: TimeInterval = 2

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

    /// coinPoint 为当前地面上任意一枚金币的位置；flowerPoints 为各朵花的顶部中心。
    func update(dt: TimeInterval, coinPoint: CGPoint?, flowerPoints: [CGPoint]) {
        hoverPhase += CGFloat(dt) * 3.2
        position.y += sin(hoverPhase) * 0.35

        switch state {
        case let .hovering(remaining):
            let left = remaining - dt
            if left > 0 {
                state = .hovering(left)
            } else {
                state = planNext(coinPoint: coinPoint, flowerPoints: flowerPoints)
            }
        case let .resting(remaining):
            let left = remaining - dt
            state = left > 0 ? .resting(left) : .hovering(TimeInterval.random(in: 0.2...0.5))
        case let .flying(target, restOnArrive):
            let dx = target.x - position.x
            let dy = target.y - position.y
            let distance = max(sqrt(dx * dx + dy * dy), 0.001)
            let step = Self.speed * CGFloat(dt)
            if distance <= step {
                position = target
                state = restOnArrive
                    ? .resting(Self.restDuration)
                    : .hovering(TimeInterval.random(in: 0.35...0.9))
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

    /// 每轮飞行结束后的目的地决策：优先级为落花 > 探花 > 金币 > 自由随机点
    private func planNext(coinPoint: CGPoint?, flowerPoints: [CGPoint]) -> State {
        let roll = Double.random(in: 0..<1)
        if let flower = flowerPoints.randomElement() {
            if roll < Self.restOnFlowerChance {
                // 落在花心上方停 2 秒
                let target = CGPoint(x: flower.x, y: min(flower.y + 2, altitudeRange.upperBound))
                return .flying(target, restOnArrive: true)
            }
            if roll < Self.visitFlowerChance {
                // 掠过花上方，不落地
                let target = CGPoint(x: flower.x + CGFloat.random(in: -6...6),
                                     y: min(flower.y + 10, altitudeRange.upperBound))
                return .flying(target, restOnArrive: false)
            }
        }
        if let coinPoint, Bool.random() {
            // 飞向金币时略微抬高一点，落到金币正上方
            let target = CGPoint(x: coinPoint.x, y: min(coinPoint.y + 10, altitudeRange.upperBound))
            return .flying(target, restOnArrive: false)
        }
        let x = CGFloat.random(in: bounds.minX...max(bounds.maxX, bounds.minX + 1))
        let y = CGFloat.random(in: altitudeRange)
        return .flying(CGPoint(x: x, y: y), restOnArrive: false)
    }
}
