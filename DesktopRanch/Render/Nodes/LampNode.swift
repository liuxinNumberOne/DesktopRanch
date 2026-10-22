import SpriteKit
import GameCore

/// 左侧路灯：展开时贴在牧场条左端，点击收起整条牧场；收起后点它再展开（GDD D10 / ARCHITECTURE 7.1）。
final class LampNode: SKNode {
    private let sprite: SKSpriteNode
    private let glow: SKSpriteNode

    override init() {
        if let texture = SpriteCatalog.ui("lamp") {
            // 路灯素材 12×28px；显示高度约 36pt，与旧占位路灯接近，避免撑满牧场条。
            let height: CGFloat = 36
            let aspect = texture.size().width / max(texture.size().height, 1)
            sprite = SKSpriteNode(texture: texture, size: CGSize(width: height * aspect, height: height))
        } else {
            sprite = SKSpriteNode(color: NSColor(calibratedRed: 1.0, green: 0.85, blue: 0.45, alpha: 1),
                                  size: CGSize(width: 10, height: 34))
        }
        glow = SKSpriteNode(color: NSColor(calibratedRed: 1.0, green: 0.9, blue: 0.5, alpha: 0.25),
                            size: CGSize(width: 18, height: 18))
        super.init()
        name = "ui.lamp"
        zPosition = 100

        sprite.anchorPoint = CGPoint(x: 0.5, y: 0)
        sprite.name = "ui.lamp"
        glow.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        glow.position = CGPoint(x: 0, y: sprite.size.height * 0.85)
        glow.name = "ui.lamp"

        addChild(glow)
        addChild(sprite)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// 收起时路灯居中并稍微放大，成为窗口里唯一的可点元素
    func apply(collapsed: Bool) {
        if collapsed {
            setScale(1.4)
            glow.alpha = 1
            glow.run(.repeatForever(.sequence([
                .fadeAlpha(to: 0.55, duration: 1.2),
                .fadeAlpha(to: 1, duration: 1.2),
            ])), withKey: "breath")
        } else {
            setScale(1)
            removeAction(forKey: "breath")
            glow.alpha = 0.6
        }
    }
}
