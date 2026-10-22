import SpriteKit
import GameCore

/// 左侧路灯：展开时贴在牧场条左端，点击收起整条牧场；收起后点它再展开（GDD D10 / ARCHITECTURE 7.1）。
final class LampNode: SKNode {
    private let post: SKSpriteNode
    private let head: SKSpriteNode
    private let glow: SKSpriteNode

    override init() {
        post = SKSpriteNode(color: NSColor(calibratedRed: 0.30, green: 0.26, blue: 0.22, alpha: 1),
                            size: CGSize(width: 3, height: 34))
        head = SKSpriteNode(color: NSColor(calibratedRed: 1.0, green: 0.85, blue: 0.45, alpha: 1),
                            size: CGSize(width: 10, height: 10))
        glow = SKSpriteNode(color: NSColor(calibratedRed: 1.0, green: 0.9, blue: 0.5, alpha: 0.25),
                            size: CGSize(width: 18, height: 18))
        super.init()
        name = "ui.lamp"
        zPosition = 100

        post.anchorPoint = CGPoint(x: 0.5, y: 0)
        post.name = "ui.lamp"
        head.anchorPoint = CGPoint(x: 0.5, y: 0)
        head.position = CGPoint(x: 0, y: 32)
        head.name = "ui.lamp"
        glow.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        glow.position = CGPoint(x: 0, y: 40)
        glow.name = "ui.lamp"

        addChild(glow)
        addChild(post)
        addChild(head)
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
