import SpriteKit
import GameCore

/// 动物节点：优先用 SpriteCatalog 贴图，缺失时回退占位色块。
/// 纯表现状态（x、朝向、行为）只存在这里，不进 GameCore。
final class AnimalNode: SKSpriteNode {
    private enum Behavior {
        case idle(TimeInterval)
        case sleeping(TimeInterval)
        case wandering
        case chasing
        case eating
        case playing(TimeInterval)
        case rolling(TimeInterval)
    }

    let animalID: AnimalID
    let speciesID: String
    private let species: GameConfig.Animal
    /// 彩色（5 星）动物：贴图优先取 `<species>_..._<frame>_rainbow` 变体（ARCHITECTURE 7.x）
    private let isRainbow: Bool
    private(set) var isAdult: Bool
    private var behavior: Behavior = .idle(2)
    /// 追史莱姆（乌龟）剩余时长；每帧递减，到 0 重新决策
    private var chaseRemaining: TimeInterval = 0
    private var facing: CGFloat = 1
    private var groundY: CGFloat = 0
    private var bounds: CGRect = .zero
    private var bubble: BubbleNode?
    /// 生病只影响表现层：闲逛概率减半、移动速度 ×0.6（GDD 7.3）
    private var isSick = false
    /// 拖拽/跟随期间由玩家接管位置，行为状态机暂停
    private(set) var isBeingManaged = false
    /// 当前贴图动画名（idle/walk/roll/sleep/eat/play/play2），避免每帧重复开 action
    private var playingAnim: String?
    /// 本次闲逛用哪种移动动画（爬 / 滚）
    private var walkAnim = "walk"
    /// 本次玩耍用哪种动作（玩球 / 打滚）
    private var playAnimName = "play"
    /// 跟随时光标是否真的在移动；静止跟随不应该一直悬空
    private var isActuallyMoving = false
    /// 正在执行的悬停高度动画目标，避免跟随每帧重启动画
    private var hoverTarget: CGFloat?
    /// 吃食物时是否已经走到食物旁；到了就落地，不再悬空
    private var hasArrivedAtFood = false
    /// 设置里的"动物大小"：1 = 大、0.75 = 中、0.5 = 小（面积 1/4）
    private var displayScale: CGFloat = 1
    /// 竹林装饰的 x 坐标（场景坐标），由 WorldPresenter 注入；空数组表示场上没有竹林
    var bambooXs: () -> [CGFloat] = { [] }
    /// 场上所有史莱姆的 x 坐标（场景坐标），由 WorldPresenter 注入；乌龟"喜史莱姆"用它找最近的一只
    var slimeXs: () -> [CGFloat] = { [] }
    /// 胆小（史莱姆）：返回正在碰到自己的其他物种动物的 x 坐标，没有则 nil；由 WorldPresenter 注入
    var touchingThreat: () -> CGFloat? = { nil }

    /// 飞鸟类移动时飞到牧场条顶部（留 6pt 防止翅膀被窗口裁掉）；待机/睡觉落回地面。
    private static let flyTopMargin: CGFloat = 6
    /// 跟随模式与兜底路径的高度补间时长，避免高度瞬间跳变
    private static let flightTransitionDuration: TimeInterval = 0.45
    /// 还没有布局信息时的兜底悬停高度（首帧），正常飞行高度按牧场条高度算。
    private static let flyFallbackHoverPixels: CGFloat = 10
    /// 45° 斜线的路径长度系数（√2）。
    private static let flightSlopeFactor = CGFloat(2).squareRoot()

    /// 正在被玩家拖拽：高度由拖拽逻辑接管，不参与飞行高度计算
    private var isBeingDragged = false
    /// 拖拽时保持的 y（抓起瞬间的高度 + 6pt），松手前不再变
    private var dragY: CGFloat = 0

    /// 飞鸟类在待机与移动时使用不同高度；跟随时以光标是否真的在移动为准。
    private var isMovingBehavior: Bool {
        if isBeingManaged { return isActuallyMoving }
        switch behavior {
        case .wandering, .chasing: return true
        case .eating: return !hasArrivedAtFood
        case .idle, .sleeping, .playing, .rolling: return false
        }
    }

    /// 本次移动的固定飞行高度（脚底离地）；每次移动开始时重抽。
    private var movementAltitude: CGFloat?
    /// 本次移动的速度系数：鲸鱼每次飞行在正常速度的 0.3～0.5 间随机，其余物种恒为 1。
    private var speedFactor: CGFloat = 1

    /// 飞行高度上限：贴图顶部对齐牧场条顶部并留 6pt。bounds 尚未布局时用兜底值。
    private var maxFlightAltitude: CGFloat {
        guard species.movement == .fly, !isBeingDragged else { return 0 }
        guard bounds.height > 0 else {
            return Self.flyFallbackHoverPixels * PixelScale.unit * displayScale
        }
        // 贴图顶部对齐牧场条顶部；bounds 已是牧场条高度（RanchLayout.activityRect）
        return max(0, bounds.maxY - Self.flyTopMargin - groundY - size.height)
    }

    /// 每次移动开始时按物种高度范围随机一个固定巡航高度，整段移动都用它。
    private func pickMovementAltitude() -> CGFloat {
        let upper = maxFlightAltitude
        guard bounds.height > 0, upper > 1 else { return upper }
        let range = Self.flightAltitudeRange(for: species.id)
        let lower = upper * range.lowerBound
        let top = upper * range.upperBound
        guard top > lower + 1 else { return upper }
        return CGFloat.random(in: lower...top)
    }

    /// 飞行巡航高度范围（占可用高度 maxFlightAltitude 的比例）；纯表现参数，GameCore 不感知。
    private static func flightAltitudeRange(for speciesID: String) -> ClosedRange<CGFloat> {
        switch speciesID {
        case "whale": return 0.5...1.0
        default: return 0.3...0.7
        }
    }

    /// 飞行速度系数（占正常速度的比例），每次移动开始时重抽；纯表现参数，GameCore 不感知。
    private static func flightSpeedFactor(for speciesID: String) -> CGFloat {
        switch speciesID {
        case "whale": return CGFloat.random(in: 0.3...0.5)
        default: return 1
        }
    }

    /// 移动贴图的帧间隔：鲸鱼慢速游动、羊驼/大熊猫慢速档，位移变慢时迈步/扇翅同步放慢，免得脚下打滑；纯表现参数。
    private func movementTimePerFrame(_ base: TimeInterval) -> TimeInterval {
        base * (species.id == "whale" || species.movement == .slow ? 2 : 1)
    }

    private var hoverOffset: CGFloat {
        guard species.movement == .fly, isMovingBehavior, !isBeingDragged else { return 0 }
        return movementAltitude ?? maxFlightAltitude
    }

    /// 脚底贴地时的中心 y。
    private var groundRestY: CGFloat {
        groundY + size.height / 2
    }

    /// 脚底静止基准线；飞鸟类在此之上再加离地高度。
    private var restingY: CGFloat {
        groundRestY + hoverOffset
    }

    init(animal: AnimalState,
         species: GameConfig.Animal,
         isAdult: Bool,
         startPosition: CGPoint,
         displayScale: CGFloat = 1) {
        self.animalID = animal.id
        self.speciesID = species.id
        self.species = species
        self.isAdult = isAdult
        self.displayScale = displayScale
        self.isRainbow = animal.quality == .rainbow

        let pixelSize = isAdult ? species.adultPixels : species.babyPixels
        let side = CGFloat(pixelSize) * PixelScale.unit * displayScale
        let texture = Self.resolveTexture(speciesID: species.id,
                                          isAdult: isAdult,
                                          pixelSize: pixelSize,
                                          rainbow: animal.quality == .rainbow)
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
        case "whale": return .systemBlue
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
        // 胆小（史莱姆）：被别的动物碰到就跳开躲开
        if species.id == "slime", let threatX = touchingThreat() {
            flee(from: threatX)
            return
        }
        advanceIdle(dt: dt)
    }

    // MARK: - 拖拽与跟随（玩家接管位置）

    func beginDrag() {
        removeAction(forKey: "move")
        removeAction(forKey: "jump")
        // 先接管高度，避免 setBehavior / stopMotionExtras 按飞行高度把鸟瞬间弹到空中
        isBeingDragged = true
        isBeingManaged = true
        isActuallyMoving = true
        alpha = 1
        setBehavior(.idle(TimeInterval.random(in: 2...5)))
        removeAction(forKey: "hover")
        hoverTarget = nil
        bubble?.removeFromParent()
        bubble = nil
        dragY = (position.y + 6).rounded()
        position = CGPoint(x: position.x, y: dragY)
    }

    func drag(toX x: CGFloat) {
        position = CGPoint(x: x, y: dragY)
    }

    func endDrag() {
        isBeingDragged = false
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
        let wasMoving = isActuallyMoving
        isActuallyMoving = abs(dx) > 0.5
        // 每次从地面起飞时重抽固定高度；空中接着飞（光标微动）不换高度，避免忽高忽低。
        if isActuallyMoving, !wasMoving, position.y <= groundRestY + 1 {
            movementAltitude = pickMovementAltitude()
            speedFactor = Self.flightSpeedFactor(for: species.id)
        }
        stopMotionExtras(animated: true)
        playAnim(isActuallyMoving ? travelAnim : "idle", timePerFrame: isActuallyMoving ? movementTimePerFrame(0.12) : 0.4)
        guard isActuallyMoving else { return }

        // 跟随要贴手：慢速档（羊驼/大熊猫）单独补一倍，否则跟不上鼠标
        let maxSpeed = movementSpeed() * (species.movement == .slow ? 5 : 2.5)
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
                setBehavior(.idle(postWanderIdle))
            }
        case .chasing:
            let left = chaseRemaining - dt
            if left > 0, let target = nearestSlimeX() {
                chaseRemaining = left
                moveToward(targetX: target, dt: dt)
            } else {
                isActuallyMoving = false
                stopMotionExtras()
                setBehavior(.idle(postWanderIdle))
            }
        case let .playing(remaining):
            let left = remaining - dt
            if left > 0 {
                behavior = .playing(left)
            } else {
                setBehavior(.idle(TimeInterval.random(in: 1...2.5)))
            }
        case let .rolling(remaining):
            let left = remaining - dt
            if left > 0 {
                behavior = .rolling(left)
            } else {
                zRotation = 0
                setBehavior(.idle(TimeInterval.random(in: 1...2)))
            }
        case .eating:
            break
        }
    }

    private func chooseNextBehavior() {
        // 飞行类恋空：95% 直接再次起飞，落地歇脚仅占 5%；生病只降速，不改变恋空习性
        if species.movement == .fly {
            if Double.random(in: 0..<1) < 0.95 {
                startWandering()
            } else {
                startResting()
            }
            return
        }
        // 乌龟不喜动但喜欢史莱姆：先 15% 睡觉，其余 85% 按 50% 静止 / 20% 无目标移动 / 30% 追最近的史莱姆
        if species.id == "turtle" {
            chooseTurtleBehavior()
            return
        }
        let roll = Double.random(in: 0..<1)
        // 生病时闲逛概率从 60% 减半到 30%，睡觉概率保持 15%。
        let wanderChance = isSick ? 0.3 : 0.6
        if roll < wanderChance {
            startWandering()
        } else if roll < wanderChance + 0.15, canSleep {
            alpha = 0.6
            setBehavior(.sleeping(TimeInterval.random(in: 20...60)))
        } else {
            startResting()
        }
    }

    /// 乌龟专属决策：15% 睡觉；剩下 85% 重新归一化为 50% 静止 / 20% 无目标移动 / 30% 追最近的史莱姆
    private func chooseTurtleBehavior() {
        let roll = Double.random(in: 0..<1)
        if canSleep, roll < 0.15 {
            alpha = 0.6
            setBehavior(.sleeping(TimeInterval.random(in: 20...60)))
            return
        }
        let share = (roll - 0.15) / 0.85
        if share < 0.5 {
            setBehavior(.idle(TimeInterval.random(in: 2...5)))
        } else if share < 0.7 {
            startWandering()
        } else if nearestSlimeX() != nil {
            startChasing()
        } else {
            // 场上没有史莱姆：30% 追史莱姆退化为无目标移动（与大熊猫"无竹林时正常随机"同口径）
            startWandering()
        }
    }

    /// 场上最近的史莱姆 x；没有史莱姆时为 nil
    private func nearestSlimeX() -> CGFloat? {
        slimeXs().min { abs($0 - position.x) < abs($1 - position.x) }
    }

    /// 喜欢史莱姆（乌龟）：追着最近的史莱姆缓慢移动 8~16s，结束后重新决策。
    /// 速度仍走极慢档，所以史莱姆撒欢时乌龟只在后面慢慢跟。
    private func startChasing() {
        guard nearestSlimeX() != nil else {
            startWandering()
            return
        }
        alpha = 1
        chaseRemaining = TimeInterval.random(in: 8...16)
        isActuallyMoving = true
        setBehavior(.chasing)
    }

    /// 追史莱姆时逐帧朝目标靠拢；用 dt 而不是 SKAction，才能一直跟着史莱姆的实时位置
    private func moveToward(targetX: CGFloat, dt: TimeInterval) {
        let range = movementRange
        let clamped = min(max(targetX, range.lowerBound), range.upperBound)
        let dx = clamped - position.x
        // 追到身边就停下待机；否则会挂着走路帧原地踏步
        guard abs(dx) > 0.5 else {
            playAnim("idle", timePerFrame: 0.4)
            return
        }
        playAnim("walk", timePerFrame: movementTimePerFrame(0.14))
        let step = min(abs(dx), movementSpeed() * CGFloat(dt))
        position.x += dx > 0 ? step : -step
        facing = dx > 0 ? 1 : -1
        xScale = facing
    }

    /// 静止：大熊猫在待机 / 吃竹子 / 挥手玩耍之间随机；其他动物只有待机
    private func startResting() {
        guard hasPlayFrames else {
            setBehavior(.idle(TimeInterval.random(in: 2...5)))
            return
        }
        let options = hasFrames("play2") ? ["idle", "play2", "play"] : ["idle", "play"]
        switch options.randomElement() ?? "idle" {
        case "play2":
            playAnimName = "play2"
            setBehavior(.playing(TimeInterval.random(in: 3...5)))
        case "play":
            playAnimName = "play"
            setBehavior(.playing(TimeInterval.random(in: 2.5...4.5)))
        default:
            setBehavior(.idle(TimeInterval.random(in: 2...5)))
        }
    }

    private enum Locomotion {
        case walk, crawl, roll
    }

    /// 胆小（史莱姆）：被其他物种碰到就朝远离方向跳开一段；同类不吓史莱姆
    private func flee(from threatX: CGFloat) {
        guard action(forKey: "move") == nil else { return }
        let dir: CGFloat = position.x >= threatX ? 1 : -1
        startWandering(forcedTarget: position.x + dir * CGFloat.random(in: 44...88))
    }

    /// 行走方式：两脚走 / 四肢快爬 / 缓慢滚动一周，随机；没有对应帧时回退
    private func chooseLocomotion() -> Locomotion {
        if hasRollFrames {
            let modes: [Locomotion] = [.walk, .crawl, .roll]
            return modes.randomElement() ?? .walk
        }
        if hasFrames("crawl") {
            return Bool.random() ? .crawl : .walk
        }
        return .walk
    }

    /// 一次闲逛结束后的落地歇脚时长：飞行类恋空，触地即走
    private var postWanderIdle: TimeInterval {
        species.movement == .fly ? TimeInterval.random(in: 0.3...0.8) : TimeInterval.random(in: 2...5)
    }

    /// 活动区内允许的脚底中心 x 范围（扣除贴图半宽，贴边不越界）
    private var movementRange: ClosedRange<CGFloat> {
        let lower = max(bounds.minX, bounds.minX + size.width / 2)
        let upper = max(bounds.maxX - size.width / 2, lower)
        return lower...upper
    }

    private func startWandering(forcedTarget: CGFloat? = nil) {
        let range = movementRange
        // 喜竹（大熊猫）：场上有竹林时 60% 逛到竹林旁，坐下吃竹子（play2）
        let bamboo = species.id == "panda" ? bambooXs() : []
        var targetX: CGFloat
        if let forcedTarget {
            targetX = forcedTarget
        } else if !bamboo.isEmpty, Double.random(in: 0..<1) < 0.6 {
            targetX = (bamboo.randomElement() ?? position.x) + CGFloat.random(in: -36...36)
        } else {
            targetX = CGFloat.random(in: range)
        }
        targetX = min(max(targetX, range.lowerBound), range.upperBound)
        let distance = abs(targetX - position.x)
        guard distance > 1 else {
            setBehavior(.idle(postWanderIdle))
            return
        }
        alpha = 1
        facing = targetX >= position.x ? 1 : -1
        xScale = facing
        if species.movement == .fly, hasFlyFrames {
            // 飞行类移动时用扇翅帧，而不是两脚走
            walkAnim = "fly"
        } else {
            switch chooseLocomotion() {
            case .roll:
                // 缓慢滚动一周：滚完就停下，不追目标点
                startRolling()
                return
            case .crawl:
                walkAnim = "crawl"
            case .walk:
                walkAnim = "walk"
            }
        }
        speedFactor = Self.flightSpeedFactor(for: species.id)
        let speed = movementSpeed() * (walkAnim == "crawl" ? 1.7 : 1)
        setBehavior(.wandering)
        let arrive = SKAction.run { [weak self] in
            self?.isActuallyMoving = false
            self?.stopMotionExtras(animated: true)
            self?.setBehavior(.idle(self?.postWanderIdle ?? 2))
        }
        // 飞鸟类沿 45° 斜线起降；其余动物仍走地面（跳跃/弹跳类由 motionExtras 补上下动作）。
        if species.movement == .fly, let flight = flightAction(toX: targetX, speed: speed) {
            run(.sequence([flight, arrive]), withKey: "move")
            return
        }
        let duration = TimeInterval(distance / speed)
        // 只改 x，把 y 留给跳跃/飞行的 motionExtra，避免两套 action 抢高度。
        run(.sequence([
            .moveTo(x: targetX, duration: duration),
            arrive,
        ]), withKey: "move")
        startMotionExtras()
    }

    private func startEating(foodPosition: CGPoint) {
        walkAnim = travelAnim
        setBehavior(.eating)
        removeAction(forKey: "move")
        alpha = 1
        let targetX = foodPosition.x
        let distance = abs(targetX - position.x)
        speedFactor = Self.flightSpeedFactor(for: species.id)
        let speed = movementSpeed() * 1.6
        facing = targetX >= position.x ? 1 : -1
        xScale = facing
        if species.movement == .fly, let flight = flightAction(toX: targetX, speed: speed) {
            run(flight, withKey: "move")
        } else {
            let duration = max(0.2, TimeInterval(distance / speed))
            run(.moveTo(x: targetX, duration: duration), withKey: "move")
            startMotionExtras()
        }
        playAnim(travelAnim, timePerFrame: movementTimePerFrame(0.12))
    }

    /// 是否有某组动作帧（大熊猫有 roll / play / play2，其他动物没有）
    private func hasFrames(_ action: String) -> Bool {
        let stage = isAdult ? "adult" : "baby"
        return !SpriteCatalog.animalFrames(species: species.id,
                                           stage: stage,
                                           action: action,
                                           maxFrames: 1,
                                           smooth: species.artStyle == .smooth,
                                           rainbow: isRainbow).isEmpty
    }

    private var hasPlayFrames: Bool { hasFrames("play") }
    private var hasRollFrames: Bool { hasFrames("roll") }
    private var hasFlyFrames: Bool { hasFrames("fly") }

    /// 位移时用的贴图：会飞的用扇翅帧，其余用走路帧
    private var travelAnim: String {
        species.movement == .fly && hasFlyFrames ? "fly" : "walk"
    }

    /// 图集没有独立睡姿的宠物（大熊猫的 sleep 帧是从翻滚行借的）不睡觉，
    /// 否则静止时会停在翻滚开头那两帧，看起来像滚到一半卡住。
    private var canSleep: Bool { !hasRollFrames }

    /// 行走方式之一：抱团缓慢滚动一周，滚完停下
    private func startRolling() {
        let duration: TimeInterval = 2.4
        let dir: CGFloat = facing >= 0 ? 1 : -1
        let travel = min(size.width * 1.6, 70) * dir
        let targetX = min(max(position.x + travel, bounds.minX + size.width / 2),
                          max(bounds.maxX - size.width / 2, bounds.minX + size.width / 2))
        let move = SKAction.moveTo(x: targetX, duration: duration)
        move.timingMode = .easeInEaseOut
        let spin = SKAction.rotate(byAngle: -.pi * 2 * dir, duration: duration)
        run(.group([move, spin]), withKey: "rollMove")
        setBehavior(.rolling(duration))
    }

    /// 统一切换行为并同步贴图动画
    private func setBehavior(_ next: Behavior) {
        // 滚动被打断（拖拽/进食/点按）时复位角度，避免歪着进入下一个行为
        if case .rolling = behavior {
            zRotation = 0
        }
        behavior = next
        hasArrivedAtFood = false
        if case .chasing = next {} else { chaseRemaining = 0 }
        if case .playing = next {} else { stopPlayBounce() }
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
            let fps: TimeInterval
            switch walkAnim {
            case "crawl": fps = movementTimePerFrame(0.09)
            case "fly": fps = movementTimePerFrame(0.12)
            default: fps = movementTimePerFrame(0.14)
            }
            playAnim(walkAnim, timePerFrame: fps)
        case .chasing:
            stopSleepBreath()
            playAnim("walk", timePerFrame: movementTimePerFrame(0.14))
        case .eating:
            stopSleepBreath()
            playAnim(travelAnim, timePerFrame: 0.12)
        case .rolling:
            stopSleepBreath()
            stopMotionExtras(animated: true)
            showRollBall()
        case .playing:
            stopSleepBreath()
            stopMotionExtras(animated: true)
            playAnim(playAnimName, timePerFrame: 0.22)
            guard playAnimName == "play" else { break }
            // 挥手玩耍时原地小幅弹跳；吃竹子保持安静
            let up = SKAction.moveBy(x: 0, y: 3, duration: 0.18)
            up.timingMode = .easeOut
            let down = SKAction.moveBy(x: 0, y: -3, duration: 0.18)
            down.timingMode = .easeIn
            run(.repeatForever(.sequence([up, down])), withKey: "playBounce")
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

    private func stopPlayBounce() {
        guard action(forKey: "playBounce") != nil else { return }
        removeAction(forKey: "playBounce")
        position.y = restingY.rounded()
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
        let frames = SpriteCatalog.animalFrames(species: species.id,
                                                stage: stage,
                                                action: action,
                                                smooth: species.artStyle == .smooth,
                                                rainbow: isRainbow)
        guard frames.count >= 2 else {
            if let first = frames.first {
                texture = first
            }
            return
        }
        let animate = SKAction.animate(with: frames, timePerFrame: timePerFrame, resize: false, restore: false)
        run(.repeatForever(animate), withKey: "anim")
    }

    /// 图集 roll 行的姿态凑不出完整 360°，这里取抱团帧当球，由节点自转补足"侧身滚一周"。
    private func showRollBall() {
        let stage = isAdult ? "adult" : "baby"
        guard let ball = SpriteCatalog.animal(species: species.id,
                                              stage: stage,
                                              action: "roll",
                                              frame: 2,
                                              smooth: species.artStyle == .smooth,
                                              rainbow: isRainbow) else {
            playAnim("roll", timePerFrame: 0.09)
            return
        }
        removeAction(forKey: "anim")
        playingAnim = "roll"
        texture = ball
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
            // 兜底：没有可用飞行路径时直接补间到本次固定高度（不做上下浮动）。
            let target = restingY.rounded()
            let rise = SKAction.moveTo(y: target, duration: Self.flightTransitionDuration)
            rise.timingMode = .easeInEaseOut
            run(rise, withKey: "motionExtra")
        default:
            position.y = restingY.rounded()
        }
    }

    /// 45° 起降的飞行路径：斜升 → 平飞 → 斜降，并正好落在 targetX。
    /// 起降段水平/垂直分量同速，所以整条路径速度 = 水平移动速度（45pt/s，生病 ×0.6）。
    /// 巡航高度在每次移动开始时按物种范围随机并保持固定；距离不足时自动降低。
    /// 返回 nil 表示当前无法规划。
    private func flightAction(toX targetX: CGFloat, speed: CGFloat) -> SKAction? {
        let distance = abs(targetX - position.x)
        let altitude = pickMovementAltitude()
        movementAltitude = altitude
        guard speed > 0, altitude > 1 else { return nil }
        // 接替旧的悬停/浮动动画，避免两个 action 同时改 y。
        removeAction(forKey: "hover")
        removeAction(forKey: "motionExtra")
        hoverTarget = nil

        let dir: CGFloat = targetX >= position.x ? 1 : -1
        let startY = position.y
        let baseY = groundRestY
        let startAltitude = max(0, startY - baseY)
        // 目标比当前高度还近（或几乎原地）：45° 落不到目标，按更陡的直线斜落。
        if distance <= 1 || distance < startAltitude {
            return straightDescentAction(toX: targetX, speed: speed)
        }

        // 峰值高度受随机高度和"斜升 + 斜降的水平距离不超过总距离"共同约束。
        let peak = startAltitude > altitude
            ? altitude
            : min(altitude, (distance + startAltitude) / 2)
        let climbDistance = abs(peak - startAltitude)
        let cruiseDistance = distance - climbDistance - peak
        guard cruiseDistance >= 0 else {
            return straightDescentAction(toX: targetX, speed: speed)
        }

        let slope = Self.flightSlopeFactor
        let climbLength = climbDistance * slope
        let descentLength = peak * slope
        let totalLength = climbLength + cruiseDistance + descentLength
        let duration = TimeInterval(totalLength / speed)

        let startX = position.x
        return SKAction.customAction(withDuration: duration) { [weak self] _, elapsed in
            guard let self else { return }
            let travelled = min(totalLength, speed * elapsed)
            var x: CGFloat
            var y: CGFloat
            if travelled < climbLength {
                let f = climbLength > 0 ? travelled / climbLength : 1
                x = startX + dir * climbDistance * f
                y = startY + (baseY + peak - startY) * f
            } else if travelled < climbLength + cruiseDistance {
                x = startX + dir * (climbDistance + travelled - climbLength)
                y = baseY + peak
            } else {
                let f = peak > 0 ? (travelled - climbLength - cruiseDistance) / descentLength : 1
                x = startX + dir * (climbDistance + cruiseDistance + peak * f)
                y = baseY + peak * (1 - f)
            }
            self.position = CGPoint(x: x, y: y)
        }
    }

    /// 目标比当前高度还近时，按直线斜落到目标点（略陡于 45°，但仍不是垂直落地）。
    private func straightDescentAction(toX targetX: CGFloat, speed: CGFloat) -> SKAction {
        let altitude = max(0, position.y - groundRestY)
        let distance = abs(targetX - position.x)
        let length = (distance * distance + altitude * altitude).squareRoot()
        let duration = TimeInterval(max(length, 1) / max(speed, 1))
        return SKAction.move(to: CGPoint(x: targetX, y: groundRestY), duration: duration)
    }

    /// 空中被打断（拖拽松手、睡觉、食物消失等）时，沿当前朝向 45° 滑降；
    /// 斜线速度与飞行移动速度一致，贴边时夹住 x 避免滑出活动区。
    private func startDiagonalLanding(toY target: CGFloat) {
        let altitude = position.y - target
        let dir: CGFloat = facing >= 0 ? 1 : -1
        var landX = position.x + dir * altitude
        if !bounds.isEmpty {
            let minX = bounds.minX + size.width / 2
            let maxX = max(bounds.maxX - size.width / 2, minX)
            landX = min(max(landX, minX), maxX)
        }
        let duration = TimeInterval(altitude * Self.flightSlopeFactor / max(movementSpeed(), 1))
        removeAction(forKey: "hover")
        hoverTarget = nil
        let move = SKAction.move(to: CGPoint(x: landX, y: target), duration: duration)
        run(move, withKey: "hover")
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
        // 跟随/拖拽期间位置由玩家逐帧接管，斜向补间会和 x 位移打架，仍用直接补间。
        if !isBeingManaged, target < position.y {
            startDiagonalLanding(toY: target)
            return
        }
        // 跟随每帧都会调用；目标没变且动画已在跑时不要重启动画。
        if let hoverTarget, abs(hoverTarget - target) < 0.5, action(forKey: "hover") != nil {
            return
        }

        removeAction(forKey: "hover")
        hoverTarget = target
        let move = SKAction.moveTo(y: target, duration: Self.flightTransitionDuration)
        move.timingMode = .easeInEaseOut
        run(.sequence([
            move,
            .run { [weak self] in self?.hoverTarget = nil },
        ]), withKey: "hover")
    }

    private func movementSpeed() -> CGFloat {
        Self.speed(for: species.movement) * speedFactor * (isSick ? 0.6 : 1)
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
            let fps: TimeInterval = {
                switch again {
                case "walk": return movementTimePerFrame(0.12)
                case "fly": return movementTimePerFrame(0.12)
                case "crawl": return movementTimePerFrame(0.09)
                case "roll": return 0.09
                case "play", "play2": return 0.22
                default: return 0.4
                }
            }()
            playAnim(again, timePerFrame: fps)
        } else {
            playAnim("idle", timePerFrame: 0.4)
        }
    }

    private static func resolveTexture(speciesID: String,
                                       isAdult: Bool,
                                       pixelSize: Int,
                                       rainbow: Bool) -> SKTexture {
        let stage = isAdult ? "adult" : "baby"
        if let tex = SpriteCatalog.animal(species: speciesID,
                                          stage: stage,
                                          action: "idle",
                                          frame: 0,
                                          rainbow: rainbow) {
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
        case .slow: return 10
        case .crawl: return 10
        }
    }
}
