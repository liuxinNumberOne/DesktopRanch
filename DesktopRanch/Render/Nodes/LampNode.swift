import SpriteKit
import GameCore

/// 左侧路灯：展开时贴在牧场条左端，点击收起整条牧场；收起后点它再展开（GDD D10 / ARCHITECTURE 7.1）。
final class LampNode: SKNode {
    private let sprite: SKSpriteNode
    private let glow: SKSpriteNode

    /// - Parameter designHeight: 贴图设计高度（0.45×牧场基准高），由 RanchScene 再按牧场高度 setScale
    init(designHeight: CGFloat) {
        if let texture = SpriteCatalog.ui("lamp") {
            let aspect = texture.size().width / max(texture.size().height, 1)
            sprite = SKSpriteNode(texture: texture, size: CGSize(width: designHeight * aspect, height: designHeight))
        } else {
            sprite = SKSpriteNode(color: NSColor(calibratedRed: 1.0, green: 0.85, blue: 0.45, alpha: 1),
                                  size: CGSize(width: designHeight * 0.25, height: designHeight))
        }
        let glowSize = designHeight * 0.25
        glow = SKSpriteNode(color: NSColor(calibratedRed: 1.0, green: 0.9, blue: 0.5, alpha: 0.25),
                            size: CGSize(width: glowSize, height: glowSize))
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

    /// 收起时位置与大小保持不变（缩放会造成上漂并把灯顶裁出窗口），只保留光晕呼吸提示
    func apply(collapsed: Bool) {
        if collapsed {
            glow.alpha = 1
            glow.run(.repeatForever(.sequence([
                .fadeAlpha(to: 0.55, duration: 1.2),
                .fadeAlpha(to: 1, duration: 1.2),
            ])), withKey: "breath")
        } else {
            removeAction(forKey: "breath")
            glow.alpha = 0.6
        }
    }
}
