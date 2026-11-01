import SpriteKit
import GameCore

/// 地面可点物品的统一身份：Render 只按这个协议取 id，不关心具体是金币还是便便。
protocol GroundItemNode: AnyObject {
    var itemID: GroundItemID { get }
}

final class CoinNode: SKSpriteNode, GroundItemNode {
    let itemID: GroundItemID
    let value: Int

    init(itemID: GroundItemID, value: Int, size: CGFloat = 5 * PixelScale.unit) {
        self.itemID = itemID
        self.value = value
        let texture = SpriteCatalog.ui("coin")
            ?? PixelScale.placeholderTexture(color: .systemYellow, pixelSize: Int(size / PixelScale.unit))
        super.init(texture: texture, color: .clear, size: CGSize(width: size, height: size))
        name = "pickup"
        zPosition = 15
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

final class PoopNode: SKSpriteNode, GroundItemNode {
    let itemID: GroundItemID

    init(itemID: GroundItemID, size: CGFloat = 4 * PixelScale.unit) {
        self.itemID = itemID
        let texture = SpriteCatalog.ui("poop")
            ?? PixelScale.placeholderTexture(color: NSColor(calibratedRed: 0.42, green: 0.29, blue: 0.16, alpha: 1),
                                             pixelSize: Int(size / PixelScale.unit))
        super.init(texture: texture, color: .clear, size: CGSize(width: size, height: size))
        name = "pickup"
        zPosition = 5
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

final class FoodNode: SKSpriteNode {
    let itemID: GroundItemID

    /// iconName：物品不在 ui 食物命名规则内时的兜底（地面药瓶用 "medicine"）。
    init(itemID: GroundItemID, foodItemID: String, fallbackColor: NSColor, size: CGFloat = 5 * PixelScale.unit, iconName: String? = nil) {
        self.itemID = itemID
        let texture = iconName.flatMap { SpriteCatalog.ui($0) }
            ?? SpriteCatalog.food(itemID: foodItemID)
            ?? PixelScale.placeholderTexture(color: fallbackColor, pixelSize: Int(size / PixelScale.unit))
        super.init(texture: texture, color: .clear, size: CGSize(width: size, height: size))
        name = "food"
        zPosition = 5
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

final class BubbleNode: SKLabelNode {
    init(text: String, color: NSColor) {
        super.init()
        self.text = text
        fontName = "PingFang SC"
        fontSize = 9
        fontColor = color
        verticalAlignmentMode = .bottom
        horizontalAlignmentMode = .center
        zPosition = 20
        name = "bubble"
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

final class ToastNode: SKLabelNode {
    init(message: String) {
        super.init()
        text = message
        fontName = "PingFang SC"
        fontSize = 11
        fontColor = .white
        verticalAlignmentMode = .center
        horizontalAlignmentMode = .center
        zPosition = 200
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show(in scene: SKScene, at point: CGPoint, duration: TimeInterval = 1.6) {
        position = point
        scene.addChild(self)
        run(.sequence([
            .fadeIn(withDuration: 0.12),
            .wait(forDuration: duration),
            .fadeOut(withDuration: 0.3),
            .removeFromParent(),
        ]))
    }
}
