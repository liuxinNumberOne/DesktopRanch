import SpriteKit

/// 右侧小屋 HUD：房子本体即菜单开关，点击向左弹出快捷食物/商店/牧场/设置四个图标按钮。
/// 贴图设计高 84pt（0.7×牧场基准高），按宽高比宽约 127pt。
/// 金币数字不在此展示（商店面板内有）。所有可点元素都挂在 `ui.` 名字下，走统一穿透判定。
final class HouseNode: SKNode {
    var onToggleMenu: (() -> Void)?
    var onQuickFood: (() -> Void)?
    var onShop: (() -> Void)?
    var onPasture: (() -> Void)?
    var onSettings: (() -> Void)?

    private let background: SKSpriteNode
    private var menuButtons: [SKNode] = []
    private var isMenuExpanded = false
    private var currentQuickFoodID = ""
    private weak var quickFoodIcon: SKSpriteNode?
    private weak var quickFoodFallback: SKLabelNode?

    private(set) var houseSize: CGSize
    /// 房子贴图画出来的实际高度
    private let houseTopY: CGFloat
    /// 菜单按钮边长
    private let menuButtonSize: CGFloat = 22
    /// 菜单弹出高度：按钮顶边与房子顶边对齐
    private var menuY: CGFloat { houseTopY - menuButtonSize / 2 }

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

        menuButtons = makeMenuButtons()
        menuButtons.forEach {
            $0.isHidden = true
            addChild($0)
        }
        setMenuExpanded(false)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(quickFoodID: String) {
        guard quickFoodID != currentQuickFoodID else { return }
        currentQuickFoodID = quickFoodID
        if let texture = SpriteCatalog.food(itemID: quickFoodID) {
            quickFoodIcon?.texture = texture
            quickFoodIcon?.isHidden = false
            quickFoodFallback?.isHidden = true
        } else {
            quickFoodIcon?.isHidden = true
            quickFoodFallback?.isHidden = false
        }
    }

    func setMenuExpanded(_ expanded: Bool, autoCollapseAfter seconds: TimeInterval = 5) {
        isMenuExpanded = expanded
        menuButtons.forEach { $0.isHidden = !expanded }
        removeAction(forKey: "autoCollapse")
        guard expanded else { return }
        run(.sequence([
            .wait(forDuration: seconds),
            .run { [weak self] in self?.setMenuExpanded(false) },
        ]), withKey: "autoCollapse")
    }

    var menuExpanded: Bool { isMenuExpanded }

    private func makeMenuButtons() -> [SKNode] {
        var buttons: [SKNode] = []
        let items: [(name: String, title: String, icon: String)] = [
            ("ui.quickfood", "🍲", ""),
            ("ui.shop", "🛒", "icon_shop"),
            ("ui.pasture", "🐾", "icon_pasture"),
            ("ui.settings", "⚙️", "icon_settings"),
        ]
        for (index, item) in items.enumerated() {
            let container = SKNode()
            container.name = item.name
            container.position = CGPoint(x: -16 - CGFloat(index) * 26, y: menuY)

            let background = SKSpriteNode(color: NSColor(calibratedRed: 0.24, green: 0.18, blue: 0.12, alpha: 0.85),
                                          size: CGSize(width: menuButtonSize, height: menuButtonSize))
            background.name = item.name
            container.addChild(background)

            if item.name == "ui.quickfood" {
                let icon = SKSpriteNode()
                icon.size = CGSize(width: 14, height: 14)
                icon.name = item.name
                icon.isHidden = true
                container.addChild(icon)
                quickFoodIcon = icon

                // 食物贴图缺失时回退 emoji
                let label = SKLabelNode(fontNamed: "AppleColorEmoji")
                label.text = item.title
                label.fontSize = 14
                label.verticalAlignmentMode = .center
                label.horizontalAlignmentMode = .center
                label.name = item.name
                label.isHidden = true
                container.addChild(label)
                quickFoodFallback = label
            } else if let texture = SpriteCatalog.ui(item.icon) {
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
