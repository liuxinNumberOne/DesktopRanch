import SpriteKit
import GameCore

/// 地面设施（金钱蜂巢 / 布谷屋）：不显示等级，可拖动摆放；动物从它前面走过。
final class FacilityNode: SKNode {
    let facilityID: String
    let isDraggable: Bool
    private let sprite: SKSpriteNode

    var footprintWidth: CGFloat { sprite.size.width }

    init(facilityID: String, displaySize: CGFloat, isDraggable: Bool) {
        self.facilityID = facilityID
        self.isDraggable = isDraggable
        let texture = SpriteCatalog.facility(facilityID)
        sprite = SKSpriteNode(texture: texture, color: .clear,
                              size: CGSize(width: displaySize, height: displaySize))
        super.init()
        name = "facility"
        zPosition = 7

        sprite.anchorPoint = CGPoint(x: 0.5, y: 0)
        sprite.name = "facility"
        addChild(sprite)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func place(groundY: CGFloat, x: CGFloat) {
        position = CGPoint(x: x.rounded(), y: groundY.rounded())
    }

    func drag(toX x: CGFloat, groundY: CGFloat, bounds: CGRect) {
        let half = footprintWidth / 2
        let lower = bounds.minX + half
        let upper = max(bounds.maxX - half, lower)
        position = CGPoint(x: min(max(x, lower), upper).rounded(), y: groundY.rounded())
    }
}
