import SpriteKit

/// 屏幕底端水平铺满的静态草：小草（两叶）与大草（三叶）混排，脚底贴 y=0。
final class GrassStripNode: SKNode {
    /// 以成年兔显示高度为基准（GDD 14px × PixelScale）
    private static let referenceAnimalHeight = CGFloat(14) * PixelScale.unit
    private static let smallHeight = referenceAnimalHeight * 0.10
    private static let largeHeight = referenceAnimalHeight * 0.18

    private var lastWidth: CGFloat = -1
    private var lastScale: CGFloat = -1

    override init() {
        super.init()
        name = "grass"
        zPosition = 6
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// 宽度或缩放变化时重建；脚底对齐场景底边。
    func relayout(width: CGFloat, scale: CGFloat = 1) {
        let w = width.rounded()
        guard abs(w - lastWidth) > 0.5 || abs(scale - lastScale) > 0.001 else { return }
        lastWidth = w
        lastScale = scale
        removeAllChildren()

        let smallTex = SpriteCatalog.ui("grass_small")
        let largeTex = SpriteCatalog.ui("grass_large")
        guard smallTex != nil || largeTex != nil else { return }

        // 用宽度做种子，同宽重排结果稳定，避免每帧闪烁。
        var rng = SeededRNG(seed: UInt64(max(w, 1)))
        var x: CGFloat = 2
        while x < w - 2 {
            let useLarge = rng.nextUnit() < 0.42
            let texture = useLarge ? (largeTex ?? smallTex!) : (smallTex ?? largeTex!)
            let targetH = (useLarge ? Self.largeHeight : Self.smallHeight) * scale
            let aspect = texture.size().width / max(texture.size().height, 1)
            let targetW = max(targetH * aspect, 1)

            let blade = SKSpriteNode(texture: texture, size: CGSize(width: targetW, height: targetH))
            blade.anchorPoint = CGPoint(x: 0.5, y: 0)
            blade.position = CGPoint(x: (x + targetW / 2).rounded(), y: 0)
            blade.name = "grass"
            blade.zPosition = CGFloat(rng.nextUnit()) // 0~1，让前后层次略有差
            addChild(blade)

            let gapFactor = 0.3 + rng.nextUnit() * 0.6 // 0.3...0.9
            x += targetW + targetW * gapFactor
        }
    }
}

/// 轻量可复现随机，避免 Foundation 全局随机进 Render 规则。
private struct SeededRNG {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed == 0 ? 0xA5A5_1234_5678_9ABC : seed
    }

    mutating func next() -> UInt64 {
        // xorshift64*
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }

    mutating func nextUnit() -> CGFloat {
        CGFloat(next() % 10_000) / 10_000
    }
}
