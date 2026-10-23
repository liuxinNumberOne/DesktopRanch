import SpriteKit

/// 右侧小屋 HUD：金币牌、快捷食物、展开菜单。所有可点元素都挂在 `ui.` 名字下，走统一穿透判定。
/// 小屋贴图只有 32×22，按宽度缩放后实际约 72×50；金币/食物/展开按钮都按"房子实际高度"往上排，
/// 不能按 112pt 的整列高度摆，否则会飘到房子上方的空白里（看起来像没有操作区）。
final class HouseNode: SKNode {
    var onToggleMenu: (() -> Void)?
    var onQuickFood: (() -> Void)?
    var onShop: (() -> Void)?
    var onPasture: (() -> Void)?
    var onSettings: (() -> Void)?

    private let background: SKSpriteNode
    private let coinPlate: SKSpriteNode
    private let coinLabel = SKLabelNode(fontNamed: "Menlo-Bold")
    private let foodButton: SKSpriteNode
    private let foodLabel = SKLabelNode(fontNamed: "PingFang SC")
    private let foodIcon = SKSpriteNode()
    private let toggleLabel = SKLabelNode(fontNamed: "Menlo-Bold")
    private var menuButtons: [SKNode] = []
    private var isMenuExpanded = false

    private(set) var houseSize: CGSize
    /// 房子贴图画出来的实际高度，HUD 以它为基准往上排
    private let houseTopY: CGFloat
    private var coinY: CGFloat { houseTopY + 11 }
    private var foodY: CGFloat { houseTopY + 32 }
    private var toggleY: CGFloat { houseTopY + 53 }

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
        coinPlate = SKSpriteNode(color: NSColor(calibratedRed: 0.20, green: 0.15, blue: 0.10, alpha: 0.82),
                                 size: CGSize(width: size.width - 6, height: 18))
        foodButton = SKSpriteNode(color: NSColor(calibratedRed: 0.45, green: 0.34, blue: 0.22, alpha: 0.92),
                                  size: CGSize(width: size.width - 6, height: 20))
        super.init()
        name = "ui.house"
        zPosition = 100

        background.name = "ui.house.background"
        addChild(background)

        coinPlate.name = "ui"
        coinPlate.position = CGPoint(x: size.width / 2, y: coinY)
        addChild(coinPlate)

        coinLabel.fontSize = 10
        coinLabel.fontColor = NSColor(calibratedWhite: 0.98, alpha: 1)
        coinLabel.verticalAlignmentMode = .center
        coinLabel.horizontalAlignmentMode = .center
        coinLabel.position = CGPoint(x: size.width / 2, y: coinY)
        coinLabel.name = "ui"
        addChild(coinLabel)

        foodButton.name = "ui.quickfood"
        foodButton.position = CGPoint(x: size.width / 2, y: foodY)
        addChild(foodButton)

        foodIcon.size = CGSize(width: 12, height: 12)
        foodIcon.position = CGPoint(x: size.width / 2 - 18, y: foodY)
        foodIcon.name = "ui.quickfood"
        foodIcon.isHidden = true
        addChild(foodIcon)

        foodLabel.fontSize = 9
        foodLabel.fontColor = NSColor(calibratedWhite: 0.98, alpha: 1)
        foodLabel.verticalAlignmentMode = .center
        foodLabel.horizontalAlignmentMode = .center
        foodLabel.position = CGPoint(x: size.width / 2 + 4, y: foodY)
        foodLabel.name = "ui.quickfood"
        addChild(foodLabel)

        // 展开按钮给个深色圆底，否则白色小箭头贴在壁纸上很难发现
        let toggleBack = SKSpriteNode(color: NSColor(calibratedRed: 0.24, green: 0.18, blue: 0.12, alpha: 0.85),
                                      size: CGSize(width: 20, height: 20))
        toggleBack.name = "ui.house.toggle"
        toggleBack.position = CGPoint(x: size.width - 11, y: toggleY)
        addChild(toggleBack)

        toggleLabel.fontSize = 13
        toggleLabel.fontColor = NSColor(calibratedWhite: 0.98, alpha: 1)
        toggleLabel.verticalAlignmentMode = .center
        toggleLabel.horizontalAlignmentMode = .center
        toggleLabel.position = CGPoint(x: size.width - 11, y: toggleY)
        toggleLabel.name = "ui.house.toggle"
        addChild(toggleLabel)

        menuButtons = makeMenuButtons(houseSize: size)
        menuButtons.forEach {
            $0.isHidden = true
            addChild($0)
        }
        setMenuExpanded(false)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(wallet: Int, quickFoodName: String, quickFoodID: String) {
        coinLabel.text = "💰 \(wallet)"
        foodLabel.text = quickFoodName
        if let texture = SpriteCatalog.food(itemID: quickFoodID) {
            foodIcon.texture = texture
            foodIcon.isHidden = false
            foodLabel.position = CGPoint(x: houseSize.width / 2 + 6, y: foodY)
        } else {
            foodIcon.isHidden = true
            foodLabel.position = CGPoint(x: houseSize.width / 2, y: foodY)
        }
    }

    func setMenuExpanded(_ expanded: Bool, autoCollapseAfter seconds: TimeInterval = 5) {
        isMenuExpanded = expanded
        toggleLabel.text = expanded ? "◂" : "▸"
        menuButtons.forEach { $0.isHidden = !expanded }
        removeAction(forKey: "autoCollapse")
        guard expanded else { return }
        run(.sequence([
            .wait(forDuration: seconds),
            .run { [weak self] in self?.setMenuExpanded(false) },
        ]), withKey: "autoCollapse")
    }

    var menuExpanded: Bool { isMenuExpanded }

    private func makeMenuButtons(houseSize: CGSize) -> [SKNode] {
        var buttons: [SKNode] = []
        let items: [(name: String, title: String, icon: String)] = [
            ("ui.shop", "🛒", "icon_shop"),
            ("ui.pasture", "🐾", "icon_pasture"),
            ("ui.settings", "⚙️", "icon_settings"),
        ]
        for (index, item) in items.enumerated() {
            let container = SKNode()
            container.name = item.name
            container.position = CGPoint(x: -16 - CGFloat(index) * 26, y: foodY)

            let background = SKSpriteNode(color: NSColor(calibratedRed: 0.24, green: 0.18, blue: 0.12, alpha: 0.85),
                                          size: CGSize(width: 22, height: 22))
            background.name = item.name
            container.addChild(background)

            if let texture = SpriteCatalog.ui(item.icon) {
                let icon = SKSpriteNode(texture: texture)
                icon.size = CGSize(width: 14, height: 14)
                icon.name = item.name
                container.addChild(icon)
            } else {
                let label = SKLabelNode(fontNamed: "AppleColorEmoji")
                label.text = item.title
                label.fontSize = 14
                label.verticalAlignmentMode = .center
                label.horizontalAlignmentMode = .center
                label.name = item.name
                container.addChild(label)
            }

            buttons.append(container)
        }
        return buttons
    }
}
