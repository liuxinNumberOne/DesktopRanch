import SpriteKit

/// 右侧小屋 HUD：点小屋本体开关统一弹窗（牧场/商店/设置三个 tab，由 FloatingPanelController 落实）；
/// 快捷食物图标常驻在烟囱上方"冒充烟圈"，上方两枚烟圈缓慢上升淡出循环，点击图标进投喂模式。
/// 金币数字在弹窗标题栏展示。所有可点元素都挂在 `ui.` 名字下，走统一穿透判定。
final class HouseNode: SKNode {
    var onHouseTap: (() -> Void)?
    var onQuickFood: (() -> Void)?

    private let background: SKSpriteNode
    private let foodIcon = SKSpriteNode()
    private let foodFallback = SKLabelNode(fontNamed: "AppleColorEmoji")

    private(set) var houseSize: CGSize
    private var currentQuickFoodID = ""
    /// 房子贴图画出来的实际高度（图标/烟圈以它为基线往上摆）
    private let houseTopY: CGFloat
    /// 烟囱中心在贴图宽度里的比例（house.png 实测烟囱占 x 181~242 / 286，顶即全图最高点）
    private static let chimneyCenterFraction: CGFloat = 0.74
    /// 快捷食物图标边长
    private static let foodIconSize: CGFloat = 16

    init(size: CGSize) {
        houseSize = size
        if let houseTexture = SpriteCatalog.ui("house") {
            let textureSize = houseTexture.size()
            let scale = min(size.width / max(textureSize.width, 1),
                            size.height / max(textureSize.height, 1))
            let drawSize = CGSize(width: (textureSize.width * scale).rounded(),
                                  height: (textureSize.height * scale).rounded())
            background = SKSpriteNode(texture: houseTexture, size: drawSize)
            background.anchorPoint = CGPoint(x: 0.5, y: 0)
            background.position = CGPoint(x: size.width / 2, y: 0)
            houseTopY = drawSize.height
        } else {
            background = SKSpriteNode(color: NSColor(calibratedRed: 0.32, green: 0.24, blue: 0.16, alpha: 0.92),
                                      size: size)
            background.anchorPoint = .zero
            background.position = .zero
            houseTopY = size.height
        }
        super.init()
        name = "ui.house"
        zPosition = 100

        background.name = "ui.house.toggle"
        addChild(background)

        // 烟囱正上方：快捷食物 + 烟圈（都相对贴图宽度定位，跟随缩放）
        let chimneyX = background.position.x
            - background.size.width / 2 + background.size.width * Self.chimneyCenterFraction
        makeSmokeRings(chimneyX: chimneyX)

        foodIcon.size = CGSize(width: Self.foodIconSize, height: Self.foodIconSize)
        foodIcon.position = CGPoint(x: chimneyX, y: houseTopY + 10)
        foodIcon.name = "ui.quickfood"
        foodIcon.isHidden = true
        addChild(foodIcon)

        // 食物贴图缺失时回退 emoji
        foodFallback.text = "🍲"
        foodFallback.fontSize = 13
        foodFallback.verticalAlignmentMode = .center
        foodFallback.horizontalAlignmentMode = .center
        foodFallback.position = foodIcon.position
        foodFallback.name = "ui.quickfood"
        foodFallback.isHidden = true
        addChild(foodFallback)

        // 图标轻微上下浮动，像被烟托着
        let bob = SKAction.repeatForever(.sequence([
            .moveBy(x: 0, y: 1.5, duration: 0.9),
            .moveBy(x: 0, y: -1.5, duration: 0.9),
        ]))
        [foodIcon, foodFallback].forEach { $0.run(bob) }
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(quickFoodID: String) {
        guard quickFoodID != currentQuickFoodID else { return }
        currentQuickFoodID = quickFoodID
        if let texture = SpriteCatalog.food(itemID: quickFoodID) {
            foodIcon.texture = texture
            foodIcon.isHidden = false
            foodFallback.isHidden = true
        } else {
            foodIcon.isHidden = true
            foodFallback.isHidden = false
        }
    }

    /// 两枚烟圈从图标上方交替升起：放大 + 上飘 + 淡出，循环
    private func makeSmokeRings(chimneyX: CGFloat) {
        let start = CGPoint(x: chimneyX, y: houseTopY + 22)
        for (index, radius) in [4.0, 5.0].enumerated() {
            let ring = SKShapeNode(circleOfRadius: radius)
            ring.strokeColor = NSColor(calibratedWhite: 1, alpha: 1)
            ring.fillColor = .clear
            ring.lineWidth = 1.2
            ring.glowWidth = 0
            ring.position = start
            ring.alpha = 0
            addChild(ring)

            let startAlpha: CGFloat = 0.4
            let life: TimeInterval = 1.6
            let rise = SKAction.group([
                SKAction.fadeAlpha(to: 0, duration: life),
                SKAction.scale(to: 1.4, duration: life),
                SKAction.moveBy(x: 0, y: 7, duration: life),
            ])
            let cycle = SKAction.sequence([
                .run { [weak ring] in
                    ring?.alpha = startAlpha
                    ring?.setScale(1)
                    ring?.position = start
                },
                rise,
            ])
            // 交错放在 repeat 外层：两环各以 0.8s 相位差、同一 1.6s 周期交替升起
            ring.run(.sequence([.wait(forDuration: 0.8 * TimeInterval(index)), .repeatForever(cycle)]))
        }
    }
}
