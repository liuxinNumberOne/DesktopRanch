import SpriteKit
import GameCore

/// 动物节点：优先用 SpriteCatalog 贴图，缺失时回退占位色块。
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
    /// 生病只影响表现层：闲逛概率减半、移动速度 ×0.6（GDD 7.3）
    private var isSick = false
    /// 拖拽/跟随期间由玩家接管位置，行为状态机暂停
    private(set) var isBeingManaged = false
    /// 当前贴图动画名（idle/walk/sleep/eat），避免每帧重复开 action
    private var playingAnim: String?
    /// 跟随时光标是否真的在移动；静止跟随不应该一直悬空
    private var isActuallyMoving = false
    /// 正在执行的悬停高度动画目标，避免跟随每帧重启动画
    private var hoverTarget: CGFloat?
    /// 吃食物时是否已经走到食物旁；到了就落地，不再悬空
    private var hasArrivedAtFood = false
    /// 设置里的"动物大小"：1 = 大、0.75 = 中、0.5 = 小（面积 1/4）
    private var displayScale: CGFloat = 1

    /// 飞鸟类只在移动时离地 10px；待机/睡觉落回地面（GDD 3.2 飞行离地 8px）。
    private static let flyMoveHoverPixels: CGFloat = 10

    /// 飞鸟类在待机与移动时使用不同高度；跟随时以光标是否真的在移动为准。
    private var isMovingBehavior: Bool {
        if isBeingManaged { return isActuallyMoving }
        switch behavior {
        case .wandering: return true
        case .eating: return !hasArrivedAtFood
        case .idle, .sleeping: return false
        }
    }

    private var hoverOffset: CGFloat {
        guard species.movement == .fly else { return 0 }
        return isMovingBehavior ? Self.flyMoveHoverPixels * PixelScale.unit * displayScale : 0
    }

    /// 脚底静止基准线；飞鸟类在此之上再加离地高度。
    private var restingY: CGFloat {
        groundY + size.height / 2 + hoverOffset
    }

    init(animal: AnimalState,
         species: GameConfig.Animal,
         isAdult: Bool,
         startPosition: CGPoint,
         displayScale: CGFloat = 1) {
        self.animalID = animal.id
        self.species = species
        self.isAdult = isAdult
        self.displayScale = displayScale

        let pixelSize = isAdult ? species.adultPixels : species.babyPixels
        let side = CGFloat(pixelSize) * PixelScale.unit * displayScale
        let texture = Self.resolveTexture(speciesID: species.id, isAdult: isAdult, pixelSize: pixelSize)
        super.init(texture: texture, color: .clear, size: CGSize(width: side, height: side))
        name = "animal"
        zPosition = 10 + CGFloat(animal.id.rawValue % 5) * 0.1
        self.position = startPosition
        groundY = startPosition.y - side / 2
        playAnim("idle", timePerFrame: 0.4)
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
        case "panda": return .systemGray
        case "slime": return .systemPink
        case "zombie": return .systemGray
        case "turtle": return .systemMint
        default: return .systemOrange
        }
    }

    /// 设置里切换动物大小：重算尺寸并贴回地面
    func applyDisplayScale(_ scale: CGFloat) {
        guard scale != displayScale else { return }
        displayScale = scale
        let pixelSize = isAdult ? species.adultPixels : species.babyPixels
        let side = CGFloat(pixelSize) * PixelScale.unit * displayScale
        size = CGSize(width: side, height: side)
        if !bounds.isEmpty {
            layout(groundY: groundY, bounds: bounds)
        }
    }

    func layout(groundY: CGFloat, bounds: CGRect) {
        self.groundY = groundY
        self.bounds = bounds
        position.y = restingY.rounded()
        position.x = min(max(position.x, bounds.minX + size.width / 2), max(bounds.maxX - size.width / 2, bounds.minX + size.width / 2))
        position = CGPoint(x: position.x.rounded(), y: position.y.rounded())
    }

    /// 状态变化时调用（约 1Hz）：同步成长阶段、气泡、生病状态与进食目标
    func applyState(isAdult: Bool,
                    bubbleText: String?,
                    bubbleColor: NSColor,
                    foodPosition: CGPoint?,
                    isSick: Bool) {
        self.isSick = isSick
        updateStageIfNeeded(isAdult)
        updateBubble(text: bubbleText, color: bubbleColor)

        if case .eating = behavior {
            if foodPosition == nil {
                setBehavior(.idle(1))
                removeAction(forKey: "move")
                alpha = 1
            } else if action(forKey: "move") == nil {
                // 已走到食物旁：先落地，再切进食帧
                if !hasArrivedAtFood {
                    hasArrivedAtFood = true
                    stopMotionExtras(animated: true)
                }
                playAnim("eat", timePerFrame: 0.22)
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
        isActuallyMoving = true
        alpha = 1
        setBehavior(.idle(TimeInterval.random(in: 2...5)))
        // 拖拽期间保持悬停高度，不在落地动画和拖拽高度之间打架
        stopMotionExtras()
        bubble?.removeFromParent()
        bubble = nil
        position = CGPoint(x: position.x, y: restingY + 6)
    }

    func drag(toX x: CGFloat) {
        position = CGPoint(x: x, y: restingY + 6)
    }

    func endDrag() {
        isBeingManaged = false
        isActuallyMoving = false
        setBehavior(.idle(TimeInterval.random(in: 2...5)))
        // 飞鸟类由落地动画收尾；其他动物沿用落地弹跳
        guard species.movement == .fly else {
            position.y = restingY.rounded()
            let bounce = SKAction.sequence([
                .moveBy(x: 0, y: 3, duration: 0.06),
                .moveBy(x: 0, y: -3, duration: 0.1),
            ])
            run(bounce, withKey: "landing")
            return
        }
    }

    func follow(toX x: CGFloat, dt: TimeInterval) {
        isBeingManaged = true
        removeAction(forKey: "move")
        stopSleepBreath()
        alpha = 1

        let dx = x - position.x
        isActuallyMoving = abs(dx) > 0.5
        stopMotionExtras(animated: true)
        playAnim(isActuallyMoving ? "walk" : "idle", timePerFrame: isActuallyMoving ? 0.12 : 0.4)
        guard isActuallyMoving else { return }

        let maxSpeed = movementSpeed() * 2.5
        let step = min(abs(dx), maxSpeed * CGFloat(dt))
        position.x += dx > 0 ? step : -step
        facing = dx > 0 ? 1 : -1
        xScale = facing
    }

    func endFollow() {
        guard isBeingManaged else { return }
        isBeingManaged = false
        isActuallyMoving = false
        setBehavior(.idle(TimeInterval.random(in: 2...5)))
    }

    func reactToTap() {
        removeAction(forKey: "jump")
        // 跳幅不宜过大：牧场条高度有限，跳太高会把头顶/气泡裁出窗口。
        let hop: CGFloat = 10
        let up = SKAction.moveBy(x: 0, y: hop, duration: 0.14)
        up.timingMode = .easeOut
        let down = SKAction.moveBy(x: 0, y: -hop, duration: 0.14)
        down.timingMode = .easeIn
        run(.sequence([up, down]), withKey: "jump")
        let heart = SKLabelNode(text: "❤️")
        heart.fontSize = 10
        heart.position = CGPoint(x: 0, y: size.height / 2 + 10)
        heart.xScale = xScale
        heart.zPosition = 25
        addChild(heart)
        heart.run(.sequence([.moveBy(x: 0, y: 8, duration: 0.5), .fadeOut(withDuration: 0.3), .removeFromParent()]))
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
                setBehavior(.idle(1.5))
            }
        case .wandering:
            // 由移动动作完成时切回 idle
            if action(forKey: "move") == nil {
                stopMotionExtras()
                setBehavior(.idle(2))
            }
        case .eating:
            break
        }
    }

    private func chooseNextBehavior() {
        let roll = Double.random(in: 0..<1)
        // 生病时闲逛概率从 60% 减半到 30%，睡觉概率保持 15%。
        let wanderChance = isSick ? 0.3 : 0.6
        if roll < wanderChance {
            startWandering()
        } else if roll < wanderChance + 0.15 {
            alpha = 0.6
            setBehavior(.sleeping(TimeInterval.random(in: 20...60)))
        } else {
            setBehavior(.idle(TimeInterval.random(in: 2...5)))
        }
    }

    private func startWandering() {
        let targetX = CGFloat.random(in: max(bounds.minX, bounds.minX + size.width / 2)...max(bounds.maxX - size.width / 2, bounds.minX + size.width / 2))
        let distance = abs(targetX - position.x)
        guard distance > 1 else {
            setBehavior(.idle(2))
            return
        }
        alpha = 1
        let speed = movementSpeed()
        let duration = TimeInterval(distance / speed)
        facing = targetX >= position.x ? 1 : -1
        xScale = facing
        setBehavior(.wandering)
        // 只改 x，把 y 留给跳跃/飞行的 motionExtra，避免两套 action 抢高度。
        run(.sequence([
            .moveTo(x: targetX, duration: duration),
            .run { [weak self] in
                self?.isActuallyMoving = false
                self?.stopMotionExtras()
                self?.setBehavior(.idle(TimeInterval.random(in: 2...5)))
            },
        ]), withKey: "move")
        startMotionExtras()
    }

    private func startEating(foodPosition: CGPoint) {
        setBehavior(.eating)
        removeAction(forKey: "move")
        alpha = 1
        let targetX = foodPosition.x
        let distance = abs(targetX - position.x)
        let speed = movementSpeed() * 1.6
        let duration = max(0.2, TimeInterval(distance / speed))
        facing = targetX >= position.x ? 1 : -1
        xScale = facing
        run(.moveTo(x: targetX, duration: duration), withKey: "move")
        playAnim("walk", timePerFrame: 0.12)
        startMotionExtras()
    }

    /// 统一切换行为并同步贴图动画
    private func setBehavior(_ next: Behavior) {
        behavior = next
        hasArrivedAtFood = false
        switch next {
        case .idle:
            stopSleepBreath()
            stopMotionExtras(animated: true)
            playAnim("idle", timePerFrame: 0.4)
        case .sleeping:
            stopMotionExtras(animated: true)
            playAnim("sleep", timePerFrame: 0.7)
            startSleepBreath()
        case .wandering:
            stopSleepBreath()
            playAnim("walk", timePerFrame: 0.12)
        case .eating:
            stopSleepBreath()
            playAnim("walk", timePerFrame: 0.12)
        }
    }

    /// 睡眠帧本身是静态的，用透明度呼吸补一点“睡着”的感觉。
    private func startSleepBreath() {
        removeAction(forKey: "sleepBreath")
        alpha = 0.6
        let dim = SKAction.fadeAlpha(to: 0.48, duration: 1.4)
        dim.timingMode = .easeInEaseOut
        let bright = SKAction.fadeAlpha(to: 0.68, duration: 1.4)
        bright.timingMode = .easeInEaseOut
        run(.repeatForever(.sequence([dim, bright])), withKey: "sleepBreath")
    }

    private func stopSleepBreath() {
        guard action(forKey: "sleepBreath") != nil else { return }
        removeAction(forKey: "sleepBreath")
        alpha = 1
    }

    private func playAnim(_ action: String, timePerFrame: TimeInterval) {
        guard playingAnim != action else { return }
        playingAnim = action
        removeAction(forKey: "anim")

        let stage = isAdult ? "adult" : "baby"
        let frames = SpriteCatalog.animalFrames(species: species.id, stage: stage, action: action)
        guard frames.count >= 2 else {
            if let first = frames.first {
                texture = first
            }
            return
        }
        let animate = SKAction.animate(with: frames, timePerFrame: timePerFrame, resize: false, restore: false)
        run(.repeatForever(animate), withKey: "anim")
    }

    /// 跳跃/弹跳类：走动时额外上下颠；飞行类：先升到悬停高度再轻微浮动
    private func startMotionExtras() {
        removeAction(forKey: "motionExtra")
        removeAction(forKey: "hover")
        hoverTarget = nil
        switch species.movement {
        case .hop, .bounce:
            position.y = restingY.rounded()
            let up = SKAction.moveBy(x: 0, y: 5, duration: 0.11)
            up.timingMode = .easeOut
            let down = SKAction.moveBy(x: 0, y: -5, duration: 0.11)
            down.timingMode = .easeIn
            run(.repeatForever(.sequence([up, down])), withKey: "motionExtra")
        case .fly:
            let target = restingY.rounded()
            let rise = SKAction.moveTo(y: target, duration: 0.12)
            rise.timingMode = .easeOut
            let up = SKAction.moveBy(x: 0, y: 3, duration: 0.28)
            up.timingMode = .easeInEaseOut
            let down = SKAction.moveBy(x: 0, y: -3, duration: 0.28)
            down.timingMode = .easeInEaseOut
            run(.sequence([rise, .repeatForever(.sequence([up, down]))]), withKey: "motionExtra")
        default:
            position.y = restingY.rounded()
        }
    }

    private func stopMotionExtras(animated: Bool = false) {
        removeAction(forKey: "motionExtra")
        let target = restingY.rounded()

        guard animated, species.movement == .fly else {
            removeAction(forKey: "hover")
            hoverTarget = nil
            position.y = target
            return
        }
        guard abs(position.y - target) > 1 else {
            removeAction(forKey: "hover")
            hoverTarget = nil
            position.y = target
            return
        }
        // 跟随每帧都会调用；目标没变且动画已在跑时不要重启动画。
        if let hoverTarget, abs(hoverTarget - target) < 0.5, action(forKey: "hover") != nil {
            return
        }

        removeAction(forKey: "hover")
        hoverTarget = target
        let move = SKAction.moveTo(y: target, duration: 0.18)
        move.timingMode = .easeInEaseOut
        run(.sequence([
            move,
            .run { [weak self] in self?.hoverTarget = nil },
        ]), withKey: "hover")
    }

    private func movementSpeed() -> CGFloat {
        Self.speed(for: species.movement) * (isSick ? 0.6 : 1)
    }

    private func updateStageIfNeeded(_ adult: Bool) {
        guard adult != isAdult else { return }
        isAdult = adult
        let pixelSize = adult ? species.adultPixels : species.babyPixels
        let side = CGFloat(pixelSize) * PixelScale.unit * displayScale
        size = CGSize(width: side, height: side)
        position.y = restingY.rounded()
        // 换阶段后强制重开当前动画（贴图尺寸变了）
        let again = playingAnim
        playingAnim = nil
        if let again {
            playAnim(again, timePerFrame: again == "walk" ? 0.12 : 0.4)
        } else {
            playAnim("idle", timePerFrame: 0.4)
        }
    }

    private static func resolveTexture(speciesID: String, isAdult: Bool, pixelSize: Int) -> SKTexture {
        let stage = isAdult ? "adult" : "baby"
        if let tex = SpriteCatalog.animal(species: speciesID, stage: stage, action: "idle", frame: 0) {
            return tex
        }
        return PixelScale.placeholderTexture(color: color(for: speciesID), pixelSize: pixelSize)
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
