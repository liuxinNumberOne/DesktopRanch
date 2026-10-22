import AppKit
import SpriteKit

enum PixelScale {
    /// 1 素材像素 = 3 屏幕点。像素素材统一走整数倍缩放，避免抖动和糊边。
    static let unit: CGFloat = 3

    static func nearest(_ texture: SKTexture) -> SKTexture {
        texture.filteringMode = .nearest
        return texture
    }

    static func placeholderTexture(color: NSColor, pixelSize: Int) -> SKTexture {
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
