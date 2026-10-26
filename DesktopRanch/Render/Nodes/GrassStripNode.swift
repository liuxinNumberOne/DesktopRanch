import AppKit
import SpriteKit

/// 屏幕底端水平铺满的静态草：写实风格细长草叶（每丛 2~3 片），运行时合成一张纹理。
/// 用贝塞尔曲线画出弯曲、渐细的草叶并开启抗锯齿，不再走像素风；只在宽高变化时重绘。
final class GrassStripNode: SKNode {
    /// 以成年兔显示高度为基准（GDD 14px × PixelScale）
    private static let referenceAnimalHeight = CGFloat(14) * PixelScale.unit
    private static let smallHeight = referenceAnimalHeight * 0.25
    private static let largeHeight = referenceAnimalHeight * 0.45
    /// 丛间留空 = 丛宽的 0~2 倍随机
    private static let gapRange: ClosedRange<CGFloat> = 0...2
    /// 烘焙倍率：2x 贴图 + 线性过滤，保证 Retina 上也不发虚
    private static let backingScale: CGFloat = 2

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

    func relayout(width: CGFloat, scale: CGFloat = 1) {
        let w = width.rounded()
        guard abs(w - lastWidth) > 0.5 || abs(scale - lastScale) > 0.001 else { return }
        lastWidth = w
        lastScale = scale
        removeAllChildren()

        let maxHeight = max(Self.smallHeight, Self.largeHeight) * scale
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
            let useLarge = rng.nextUnit() < 0.42
            let clumpHeight = (useLarge ? Self.largeHeight : Self.smallHeight) * scale
            let bladeCount = rng.nextUnit() < 0.55 ? 2 : 3
            let clumpWidth = drawClump(at: x,
                                       height: clumpHeight,
                                       bladeCount: bladeCount,
                                       rng: &rng)

            let gapFactor = Self.gapRange.lowerBound
                + rng.nextUnit() * (Self.gapRange.upperBound - Self.gapRange.lowerBound)
            x += clumpWidth + clumpWidth * gapFactor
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

    /// 画一丛 2~3 片细长草叶，返回这一丛占用的宽度（点）
    private func drawClump(at x: CGFloat, height: CGFloat, bladeCount: Int, rng: inout SeededRNG) -> CGFloat {
        let b = Self.backingScale
        var widest: CGFloat = 0

        for index in 0..<bladeCount {
            // 叶片在丛里错开一点，避免三片完全重叠
            let baseX = x + CGFloat(index) * 1.1 + rng.nextUnit() * 0.8
            let lean = (rng.nextUnit() - 0.5) * height * 0.9
            let bladeHeight = height * (0.78 + rng.nextUnit() * 0.22)
            let width = 0.9 + rng.nextUnit() * 0.7
            // 越靠后的叶片越暗，做出层次
            let t = rng.nextUnit() * 0.35 + CGFloat(index) * 0.12
            let color = Self.bladeColor(shade: min(t, 1))

            drawBlade(baseX: baseX * b,
                      baseWidth: width * b,
                      tipX: (baseX + lean) * b,
                      tipHeight: bladeHeight * b,
                      color: color)

            widest = max(widest, abs(lean) + width + CGFloat(index) * 1.1)
        }
        return max(widest, 2)
    }

    private func drawBlade(baseX: CGFloat,
                           baseWidth: CGFloat,
                           tipX: CGFloat,
                           tipHeight: CGFloat,
                           color: NSColor) {
        let half = baseWidth / 2
        let lean = tipX - baseX
        let path = NSBezierPath()
        path.move(to: CGPoint(x: baseX - half, y: 0))
        path.curve(to: CGPoint(x: tipX, y: tipHeight),
                   controlPoint1: CGPoint(x: baseX - half + lean * 0.25, y: tipHeight * 0.42),
                   controlPoint2: CGPoint(x: tipX - lean * 0.18, y: tipHeight * 0.82))
        path.curve(to: CGPoint(x: baseX + half, y: 0),
                   controlPoint1: CGPoint(x: tipX + lean * 0.18, y: tipHeight * 0.82),
                   controlPoint2: CGPoint(x: baseX + half + lean * 0.25, y: tipHeight * 0.42))
        path.close()
        color.setFill()
        path.fill()
    }

    /// 深绿到黄绿的写实色带，shade 越大越亮
    private static func bladeColor(shade: CGFloat) -> NSColor {
        let dark = (r: CGFloat(0.20), g: CGFloat(0.36), b: CGFloat(0.15))
        let light = (r: CGFloat(0.45), g: CGFloat(0.64), b: CGFloat(0.26))
        return NSColor(srgbRed: dark.r + (light.r - dark.r) * shade,
                       green: dark.g + (light.g - dark.g) * shade,
                       blue: dark.b + (light.b - dark.b) * shade,
                       alpha: 1)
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
