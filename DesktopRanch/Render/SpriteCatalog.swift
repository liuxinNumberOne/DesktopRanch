import AppKit
import SpriteKit

/// 纹理名解析与 nearest 加载。缺失时返回 nil，由调用方回退占位色块。
enum SpriteCatalog {
    private static var cache: [String: SKTexture] = [:]
    private static var atlases: [String: SKTextureAtlas] = [:]
    private static let uiAtlas = SKTextureAtlas(named: "ui")

    /// 动物贴图：`<species>_<stage>_<action>_<frame>`，如 `rabbit_adult_walk_0`。
    /// 彩色品质优先取 `_rainbow` 变体（`<base>_rainbow`），缺失时回退普通贴图。
    /// 每种动物一个同名 `.spriteatlas`。
    static func animal(species: String,
                       stage: String,
                       action: String,
                       frame: Int,
                       smooth: Bool = false,
                       rainbow: Bool = false) -> SKTexture? {
        let preferredAtlas = atlas(named: species)
        let base = "\(species)_\(stage)_\(action)_\(frame)"
        if rainbow, let texture = texture(named: base + "_rainbow", preferredAtlas: preferredAtlas, smooth: smooth) {
            return texture
        }
        return texture(named: base, preferredAtlas: preferredAtlas, smooth: smooth)
    }

    /// 连续帧；缺帧即停。用于 `SKAction.animate`。
    static func animalFrames(species: String,
                             stage: String,
                             action: String,
                             maxFrames: Int = 8,
                             smooth: Bool = false,
                             rainbow: Bool = false) -> [SKTexture] {
        var frames: [SKTexture] = []
        for i in 0..<maxFrames {
            guard let tex = animal(species: species, stage: stage, action: action,
                                   frame: i, smooth: smooth, rainbow: rainbow) else { break }
            frames.append(tex)
        }
        return frames
    }

    /// 通用 UI / 地面物品：`coin`、`food_carrot`、`house`、`lamp` 等。
    static func ui(_ name: String) -> SKTexture? {
        texture(named: name, preferredAtlas: uiAtlas)
    }

    /// 地面设施图标：`facility_beehive` / `facility_broom` / `facility_cuckoo`
    static func facility(_ facilityID: String) -> SKTexture? {
        texture(named: "facility_\(facilityID)", preferredAtlas: uiAtlas)
    }

    static func food(itemID: String) -> SKTexture? {
        texture(named: "food_\(itemID)", preferredAtlas: uiAtlas)
    }

    private static func atlas(named name: String) -> SKTextureAtlas {
        if let cached = atlases[name] { return cached }
        let atlas = SKTextureAtlas(named: name)
        atlases[name] = atlas
        return atlas
    }

    private static func texture(named name: String,
                                preferredAtlas: SKTextureAtlas,
                                smooth: Bool = false) -> SKTexture? {
        // 同一张图按过滤方式缓存两份，避免平滑素材被像素缓存污染
        let key = smooth ? name + "#smooth" : name
        if let cached = cache[key] { return cached }

        func finish(_ texture: SKTexture) -> SKTexture {
            texture.filteringMode = smooth ? .linear : .nearest
            cache[key] = texture
            return texture
        }

        if preferredAtlas.textureNames.contains(name) {
            return finish(preferredAtlas.textureNamed(name))
        }

        guard NSImage(named: name) != nil else { return nil }
        return finish(SKTexture(imageNamed: name))
    }
}
