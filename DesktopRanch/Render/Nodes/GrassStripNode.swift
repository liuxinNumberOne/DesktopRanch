import AppKit
import SpriteKit

/// 屏幕底端水平铺满的静态草：AI 生成的草丛贴图（grass_0..3）沿底边随机平铺，
/// 运行时烘焙成一张整条纹理（单个 draw call）；只在宽高变化时重绘。
final class GrassStripNode: SKNode {
    /// 以成年兔显示高度为基准（GDD 14px × PixelScale）
    private static let referenceAnimalHeight = CGFloat(14) * PixelScale.unit
    private static let smallHeight = referenceAnimalHeight * 0.125
    private static let largeHeight = referenceAnimalHeight * 0.225
    /// 大丛概率
    private static let largeClumpChance: CGFloat = 0.42
    /// 丛间留空 = 丛宽的 0~1.2 倍随机
    private static let gapFactorRange: ClosedRange<CGFloat> = 0...1.2
    /// 烘焙倍率：2x 贴图 + 线性过滤，保证 Retina 上也不发虚
    private static let backingScale: CGFloat = 2
    private static let variantCount = 4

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

    private static func variantCGImage(_ index: Int) -> CGImage? {
        guard let texture = SpriteCatalog.ui("grass_\(index)") else { return nil }
        return texture.cgImage()
    }

    func relayout(width: CGFloat, scale: CGFloat = 1) {
        let w = width.rounded()
        guard abs(w - lastWidth) > 0.5 || abs(scale - lastScale) > 0.001 else { return }
        lastWidth = w
        lastScale = scale
        removeAllChildren()

        let variants = (0..<Self.variantCount).compactMap(Self.variantCGImage)
        guard !variants.isEmpty else { return }

        let maxHeight = Self.largeHeight * scale
        let bw = Int(max(w * Self.backingScale, 1))
        let bh = Int(max(ceil(maxHeight * Self.backingScale), 1))
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil,
                                         pixelsWide: bw,
                                         pixelsHigh: bh,
                                         bitsPerSample: 8,
                                         samplesPerPixel: 4,
                                         hasAlpha: true,
                                         isPlanar: false,
                                         colorSpaceName: .deviceRGB,
                                         bytesPerRow: 0,
                                         bitsPerPixel: 0),
              let context = NSGraphicsContext(bitmapImageRep: rep) else { return }
        rep.size = NSSize(width: bw, height: bh)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.shouldAntialias = true
        context.imageInterpolation = .high

        var rng = SeededRNG(seed: UInt64(max(w, 1)))
        var x: CGFloat = 1
        while x < w - 1 {
            let cg = variants[Int(rng.nextUnit() * CGFloat(variants.count)) % variants.count]
            let useLarge = rng.nextUnit() < Self.largeClumpChance
            let clumpHeight = (useLarge ? Self.largeHeight : Self.smallHeight) * scale
            let clumpWidth = clumpHeight * CGFloat(cg.width) / max(CGFloat(cg.height), 1)
            // bitmap 坐标原点在左下，草丛底边贴 y=0（与动物脚底同一基准线）
            context.cgContext.draw(cg, in: CGRect(x: x * Self.backingScale,
                                                  y: 0,
                                                  width: clumpWidth * Self.backingScale,
                                                  height: clumpHeight * Self.backingScale))
            let gap = clumpWidth * (Self.gapFactorRange.lowerBound
                + rng.nextUnit() * (Self.gapFactorRange.upperBound - Self.gapFactorRange.lowerBound))
            x += clumpWidth + gap
        }

        NSGraphicsContext.restoreGraphicsState()

        guard let cgImage = rep.cgImage else { return }
        let texture = SKTexture(cgImage: cgImage)
        texture.filteringMode = .linear
        let node = SKSpriteNode(texture: texture,
                                size: CGSize(width: CGFloat(bw) / Self.backingScale,
                                             height: CGFloat(bh) / Self.backingScale))
        node.anchorPoint = .zero
        node.position = .zero
        node.name = "grass"
        addChild(node)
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
