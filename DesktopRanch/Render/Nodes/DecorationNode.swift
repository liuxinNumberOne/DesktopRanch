import SpriteKit
import GameCore

/// 地面纯装饰：按配置的像素尺寸显示，脚底贴地，不参与点击判定。
final class DecorationNode: SKSpriteNode {
    let decorationID: DecorationID
    private let spec: GameConfig.Decoration

    init(decoration: DecorationState, spec: GameConfig.Decoration, displayScale: CGFloat) {
        self.decorationID = decoration.id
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
}
