import SpriteKit
import GameCore

/// 地面设施：按等级显示图标，动物从它前面走过（zPosition 在草之上、动物之下）。
final class FacilityNode: SKNode {
    let facilityID: String
    private let sprite: SKSpriteNode
    private let levelLabel = SKLabelNode(fontNamed: "Menlo-Bold")

    init(facilityID: String, displaySize: CGFloat) {
        self.facilityID = facilityID
        let texture = SpriteCatalog.facility(facilityID)
        sprite = SKSpriteNode(texture: texture, color: .clear,
                              size: CGSize(width: displaySize, height: displaySize))
        super.init()
        name = "facility"
        zPosition = 7

        sprite.anchorPoint = CGPoint(x: 0.5, y: 0)
        sprite.name = "facility"
        addChild(sprite)

        levelLabel.fontSize = 8
        levelLabel.fontColor = NSColor(calibratedWhite: 1, alpha: 0.92)
        levelLabel.horizontalAlignmentMode = .center
        levelLabel.verticalAlignmentMode = .bottom
        levelLabel.position = CGPoint(x: 0, y: displaySize + 2)
        levelLabel.name = "facility"
        addChild(levelLabel)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func apply(level: Int) {
        levelLabel.text = "Lv\(level)"
    }

    func place(groundY: CGFloat, x: CGFloat) {
        position = CGPoint(x: x.rounded(), y: groundY.rounded())
    }
}
