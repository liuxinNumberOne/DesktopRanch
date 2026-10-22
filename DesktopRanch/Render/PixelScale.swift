import AppKit
import SpriteKit

enum PixelScale {
    /// 1 素材像素 = 3 屏幕点。像素素材统一走整数倍缩放，避免抖动和糊边。
    static let unit: CGFloat = 3

    static func nearest(_ texture: SKTexture) -> SKTexture {
        texture.filteringMode = .nearest
        return texture
    }

    /// 纹理缓存：同色同尺寸的占位块共用一张纹理，SpriteKit 才能合批；
    /// 否则每枚金币/便便各占一个纹理，屏上几十个节点就是几十次 draw call。
    private static var textureCache: [String: SKTexture] = [:]

    static func placeholderTexture(color: NSColor, pixelSize: Int) -> SKTexture {
        let key = textureKey(color: color, pixelSize: pixelSize)
        if let cached = textureCache[key] { return cached }
        let texture = makePlaceholderTexture(color: color, pixelSize: pixelSize)
        textureCache[key] = texture
        return texture
    }

    private static func textureKey(color: NSColor, pixelSize: Int) -> String {
        let rgb = color.usingColorSpace(.sRGB) ?? color
        return String(format: "%d-%d-%d-%d-%d",
                      Int(rgb.redComponent * 255),
                      Int(rgb.greenComponent * 255),
                      Int(rgb.blueComponent * 255),
                      Int(rgb.alphaComponent * 255),
                      pixelSize)
    }

    private static func makePlaceholderTexture(color: NSColor, pixelSize: Int) -> SKTexture {
        let size = NSSize(width: CGFloat(pixelSize), height: CGFloat(pixelSize))
        let image = NSImage(size: size)
        image.lockFocus()
        color.setFill()
        NSRect(origin: .zero, size: size).fill()
        NSColor.black.withAlphaComponent(0.35).setStroke()
        NSBezierPath(rect: NSRect(origin: .zero, size: size).insetBy(dx: 0.5, dy: 0.5)).stroke()
        image.unlockFocus()
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return SKTexture()
        }
        return nearest(SKTexture(cgImage: cgImage))
    }
}
