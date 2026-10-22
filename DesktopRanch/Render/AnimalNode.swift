import SpriteKit
import GameCore

/// M1 占位动物：按品种/成长阶段换尺寸与颜色的方块，带待机/闲逛/睡觉/去吃行为。
/// 纯表现状态（x、朝向、行为）只存在这里，不进 GameCore。
final class AnimalNode: SKSpriteNode {
    private enum Behavior {
        case idle(TimeInterval)
        case sleeping(TimeInterval)
        case wandering
        case eating
    }

    let animalID: AnimalID
    private let species: GameConfig.Animal
    private(set) var isAdult: Bool
    private var behavior: Behavior = .idle(2)
    private var facing: CGFloat = 1
    private var groundY: CGFloat = 0
    private var bounds: CGRect = .zero
    private var bubble: BubbleNode?
    /// 拖拽/跟随期间由玩家接管位置，行为状态机暂停
    private(set) var isBeingManaged = false

    init(animal: AnimalState, species: GameConfig.Animal, isAdult: Bool, startPosition: CGPoint) {
        self.animalID = animal.id
        self.species = species
        self.isAdult = isAdult

        let pixelSize = isAdult ? species.adultPixels : species.babyPixels
        let side = CGFloat(pixelSize) * PixelScale.unit
        let texture = PixelScale.placeholderTexture(color: Self.color(for: species.id), pixelSize: pixelSize)
        super.init(texture: texture, color: .clear, size: CGSize(width: side, height: side))
        name = "animal"
        zPosition = 10 + CGFloat(animal.id.rawValue % 5) * 0.1
        self.position = startPosition
        groundY = startPosition.y - side / 2
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    static func color(for speciesID: String) -> NSColor {
        switch speciesID {
        case "rabbit": return .systemOrange
        case "cat": return .systemTeal
        case "fox": return .systemBrown
        case "parrot": return .systemGreen
        case "alpaca": return .systemPurple
        case "slime": return .systemPink
        case "zombie": return .systemGray
        case "turtle": return .systemMint
        default: return .systemOrange
        }
    }

    func layout(groundY: CGFloat, bounds: CGRect) {
        self.groundY = groundY
        self.bounds = bounds
        position.y = groundY + size.height / 2
        position.x = min(max(position.x, bounds.minX + size.width / 2), max(bounds.maxX - size.width / 2, bounds.minX + size.width / 2))
        position = CGPoint(x: position.x.rounded(), y: position.y.rounded())
    }

    /// 状态变化时调用（约 1Hz）：同步成长阶段、气泡与进食目标
    func applyState(isAdult: Bool, bubbleText: String?, bubbleColor: NSColor, foodPosition: CGPoint?) {
        updateStageIfNeeded(isAdult)
        updateBubble(text: bubbleText, color: bubbleColor)

        if case .eating = behavior {
            if foodPosition == nil {
                behavior = .idle(1)
                removeAction(forKey: "move")
                alpha = 1
            }
        } else if let foodPosition {
            startEating(foodPosition: foodPosition)
        }
    }

    /// 每帧轻量推进行为计时；移动本身由 SKAction 驱动
    func tick(dt: TimeInterval) {
        guard !isBeingManaged else { return }
        if case .eating = behavior { return }
        advanceIdle(dt: dt)
    }

    // MARK: - 拖拽与跟随（玩家接管位置）

    func beginDrag() {
        removeAction(forKey: "move")
        removeAction(forKey: "jump")
        isBeingManaged = true
        behavior = .idle(TimeInterval.random(in: 2...5))
        bubble?.removeFromParent()
        bubble = nil
        position = CGPoint(x: position.x, y: groundY + size.height / 2 + 6)
    }

    func drag(toX x: CGFloat) {
        position = CGPoint(x: x, y: groundY + size.height / 2 + 6)
    }

    func endDrag() {
        isBeingManaged = false
        let ground = groundY + size.height / 2
        position.y = ground
        let bounce = SKAction.sequence([
            .moveBy(x: 0, y: 3, duration: 0.06),
            .moveBy(x: 0, y: -3, duration: 0.1),
        ])
        run(bounce, withKey: "landing")
    }

    func follow(toX x: CGFloat, dt: TimeInterval) {
        isBeingManaged = true
        removeAction(forKey: "move")
        let maxSpeed = Self.speed(for: species.movement) * 2.5
        let dx = x - position.x
        guard abs(dx) > 0.5 else { return }
        let step = min(abs(dx), maxSpeed * CGFloat(dt))
        position.x += dx > 0 ? step : -step
        facing = dx > 0 ? 1 : -1
        xScale = facing
    }

    func endFollow() {
        guard isBeingManaged else { return }
        isBeingManaged = false
        behavior = .idle(TimeInterval.random(in: 2...5))
    }

    func reactToTap() {
        removeAction(forKey: "jump")
        let up = SKAction.moveBy(x: 0, y: 16, duration: 0.14)
        up.timingMode = .easeOut
        let down = SKAction.moveBy(x: 0, y: -16, duration: 0.14)
        down.timingMode = .easeIn
        run(.sequence([up, down]), withKey: "jump")
        let heart = SKLabelNode(text: "❤️")
        heart.fontSize = 10
        heart.position = CGPoint(x: 0, y: size.height / 2 + 14)
        heart.xScale = xScale
        heart.zPosition = 25
        addChild(heart)
        heart.run(.sequence([.moveBy(x: 0, y: 12, duration: 0.5), .fadeOut(withDuration: 0.3), .removeFromParent()]))
    }

    // MARK: - 行为

    private func advanceIdle(dt: TimeInterval) {
        switch behavior {
        case let .idle(remaining):
            let left = remaining - dt
            if left > 0 {
                behavior = .idle(left)
            } else {
                chooseNextBehavior()
            }
        case let .sleeping(remaining):
            let left = remaining - dt
            if left > 0 {
                behavior = .sleeping(left)
            } else {
                alpha = 1
                behavior = .idle(1.5)
            }
        case .wandering:
            // 由移动动作完成时切回 idle
            if action(forKey: "move") == nil {
                behavior = .idle(2)
            }
        case .eating:
            break
        }
    }

    private func chooseNextBehavior() {
        let roll = Double.random(in: 0..<1)
        if roll < 0.6 {
            startWandering()
        } else if roll < 0.75 {
            behavior = .sleeping(TimeInterval.random(in: 20...60))
            alpha = 0.6
        } else {
            behavior = .idle(TimeInterval.random(in: 2...5))
        }
    }

    private func startWandering() {
        let targetX = CGFloat.random(in: max(bounds.minX, bounds.minX + size.width / 2)...max(bounds.maxX - size.width / 2, bounds.minX + size.width / 2))
        let distance = abs(targetX - position.x)
        guard distance > 1 else {
            behavior = .idle(2)
            return
        }
        let speed = Self.speed(for: species.movement)
        let duration = TimeInterval(distance / speed)
        facing = targetX >= position.x ? 1 : -1
        xScale = facing
        behavior = .wandering
        run(.sequence([
            .move(to: CGPoint(x: targetX, y: position.y), duration: duration),
            .run { [weak self] in self?.behavior = .idle(TimeInterval.random(in: 2...5)) },
        ]), withKey: "move")
    }

    private func startEating(foodPosition: CGPoint) {
        behavior = .eating
        removeAction(forKey: "move")
        alpha = 1
        let targetX = foodPosition.x
        let distance = abs(targetX - position.x)
        let speed = Self.speed(for: species.movement) * 1.6
        let duration = max(0.2, TimeInterval(distance / speed))
        facing = targetX >= position.x ? 1 : -1
        xScale = facing
        run(.move(to: CGPoint(x: targetX, y: position.y), duration: duration), withKey: "move")
    }

    private func updateStageIfNeeded(_ adult: Bool) {
        guard adult != isAdult else { return }
        isAdult = adult
        let pixelSize = adult ? species.adultPixels : species.babyPixels
        let side = CGFloat(pixelSize) * PixelScale.unit
        texture = PixelScale.placeholderTexture(color: Self.color(for: species.id), pixelSize: pixelSize)
        size = CGSize(width: side, height: side)
        position.y = groundY + side / 2
    }

    private func updateBubble(text: String?, color: NSColor) {
        guard let text else {
            bubble?.removeFromParent()
            bubble = nil
            return
        }
        if bubble == nil {
            let node = BubbleNode(text: text, color: color)
            node.position = CGPoint(x: 0, y: size.height / 2 + 8)
            node.xScale = xScale
            addChild(node)
            bubble = node
        } else {
            bubble?.text = text
            bubble?.fontColor = color
        }
    }

    private static func speed(for movement: GameConfig.Animal.Movement) -> CGFloat {
        // 纯表现速度，不属于游戏数值（GameCore 不感知）
        switch movement {
        case .walk: return 40
        case .hop: return 50
        case .fly: return 45
        case .bounce: return 55
        case .slow: return 20
        case .crawl: return 10
        }
    }
}
