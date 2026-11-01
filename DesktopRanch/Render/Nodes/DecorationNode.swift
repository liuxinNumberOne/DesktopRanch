import SpriteKit
import GameCore

/// 地面纯装饰：按配置的像素尺寸显示，脚底贴地，不参与点击判定。
final class DecorationNode: SKSpriteNode {
    let decorationID: DecorationID
    /// 装饰配置 id（fence/sign/flower），供"喜竹"之类的习性判断用
    let itemID: String
    private let spec: GameConfig.Decoration

    init(decoration: DecorationState, spec: GameConfig.Decoration, displayScale: CGFloat) {
        self.decorationID = decoration.id
        self.itemID = spec.id
        self.spec = spec
        let side = CGFloat(spec.pixels) * PixelScale.unit * displayScale
        let texture = SpriteCatalog.ui("decor_\(spec.id)")
            ?? PixelScale.placeholderTexture(color: .systemPink, pixelSize: max(spec.pixels, 1))
        super.init(texture: texture,
                   color: .clear,
                   size: CGSize(width: side, height: side))
        name = "decoration"
        anchorPoint = CGPoint(x: 0.5, y: 0)
        zPosition = 7
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func applyDisplayScale(_ scale: CGFloat) {
        let side = CGFloat(spec.pixels) * PixelScale.unit * scale
        size = CGSize(width: side, height: side)
    }

    func place(groundY: CGFloat, x: CGFloat) {
        position = CGPoint(x: x.rounded(), y: groundY.rounded())
    }

    /// 拖动时按节点宽度夹在活动区内，避免一半身子被小屋/路灯挡住
    func drag(toX x: CGFloat, groundY: CGFloat, bounds: CGRect) {
        let half = size.width / 2
        let lower = bounds.minX + half
        let upper = max(bounds.maxX - half, lower)
        position = CGPoint(x: min(max(x, lower), upper).rounded(), y: groundY.rounded())
    }
}
