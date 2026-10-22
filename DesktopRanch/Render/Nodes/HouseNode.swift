import SpriteKit

/// 右侧小屋 HUD：金币牌、快捷食物、展开菜单。所有可点元素都挂在 `ui.` 名字下，走统一穿透判定。
final class HouseNode: SKNode {
    var onToggleMenu: (() -> Void)?
    var onQuickFood: (() -> Void)?
    var onShop: (() -> Void)?
    var onPasture: (() -> Void)?
    var onSettings: (() -> Void)?

    private let background: SKSpriteNode
    private let coinLabel = SKLabelNode(fontNamed: "Menlo-Bold")
    private let foodLabel = SKLabelNode(fontNamed: "PingFang SC")
    private let toggleLabel = SKLabelNode(fontNamed: "Menlo-Bold")
    private var menuButtons: [SKNode] = []
    private var isMenuExpanded = false

    private(set) var houseSize: CGSize

    init(size: CGSize) {
        houseSize = size
        background = SKSpriteNode(color: NSColor(calibratedRed: 0.32, green: 0.24, blue: 0.16, alpha: 0.92),
                                  size: size)
        super.init()
        name = "ui.house"
        zPosition = 100

        background.name = "ui.house.background"
        background.anchorPoint = .zero
        addChild(background)

        coinLabel.fontSize = 11
        coinLabel.fontColor = NSColor(calibratedWhite: 0.98, alpha: 1)
        coinLabel.verticalAlignmentMode = .center
        coinLabel.horizontalAlignmentMode = .center
        coinLabel.position = CGPoint(x: size.width / 2, y: size.height - 32)
        coinLabel.name = "ui"
        addChild(coinLabel)

        let foodButton = SKSpriteNode(color: NSColor(calibratedRed: 0.45, green: 0.34, blue: 0.22, alpha: 1),
                                      size: CGSize(width: size.width - 12, height: 24))
        foodButton.name = "ui.quickfood"
        foodButton.position = CGPoint(x: size.width / 2, y: 44)
        addChild(foodButton)

        foodLabel.fontSize = 10
        foodLabel.fontColor = NSColor(calibratedWhite: 0.98, alpha: 1)
        foodLabel.verticalAlignmentMode = .center
        foodLabel.horizontalAlignmentMode = .center
        foodLabel.position = CGPoint(x: size.width / 2, y: 44)
        foodLabel.name = "ui.quickfood"
        addChild(foodLabel)

        toggleLabel.fontSize = 14
        toggleLabel.fontColor = NSColor(calibratedWhite: 0.95, alpha: 1)
        toggleLabel.verticalAlignmentMode = .center
        toggleLabel.horizontalAlignmentMode = .center
        toggleLabel.position = CGPoint(x: 12, y: size.height - 14)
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

    func update(wallet: Int, quickFoodName: String) {
        coinLabel.text = "💰 \(wallet)"
        foodLabel.text = "🥕 \(quickFoodName)"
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
        let items: [(name: String, title: String)] = [
            ("ui.shop", "🛒"),
            ("ui.pasture", "🐾"),
            ("ui.settings", "⚙️"),
        ]
        for (index, item) in items.enumerated() {
            let container = SKNode()
            container.name = item.name
            container.position = CGPoint(x: -24 - CGFloat(index) * 28, y: houseSize.height - 32)

            let background = SKSpriteNode(color: NSColor(calibratedRed: 0.24, green: 0.18, blue: 0.12, alpha: 0.85),
                                          size: CGSize(width: 24, height: 24))
            background.name = item.name
            container.addChild(background)

            let label = SKLabelNode(fontNamed: "AppleColorEmoji")
            label.text = item.title
            label.fontSize = 16
            label.verticalAlignmentMode = .center
            label.horizontalAlignmentMode = .center
            label.name = item.name
            container.addChild(label)

            buttons.append(container)
        }
        return buttons
    }
}
