import AppKit
import SpriteKit

/// 纹理名解析与 nearest 加载。缺失时返回 nil，由调用方回退占位色块。
enum SpriteCatalog {
    private static var cache: [String: SKTexture] = [:]
    private static var atlases: [String: SKTextureAtlas] = [:]
    private static let uiAtlas = SKTextureAtlas(named: "ui")

    /// 动物贴图：`<species>_<stage>_<action>_<frame>`，如 `rabbit_adult_walk_0`。
    /// 每种动物一个同名 `.spriteatlas`。
    static func animal(species: String, stage: String, action: String, frame: Int) -> SKTexture? {
        let name = "\(species)_\(stage)_\(action)_\(frame)"
        return texture(named: name, preferredAtlas: atlas(named: species))
    }

    /// 连续帧；缺帧即停。用于 `SKAction.animate`。
    static func animalFrames(species: String, stage: String, action: String, maxFrames: Int = 8) -> [SKTexture] {
        var frames: [SKTexture] = []
        for i in 0..<maxFrames {
            guard let tex = animal(species: species, stage: stage, action: action, frame: i) else { break }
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

    private static func texture(named name: String, preferredAtlas: SKTextureAtlas) -> SKTexture? {
        if let cached = cache[name] { return cached }

        if preferredAtlas.textureNames.contains(name) {
            let texture = PixelScale.nearest(preferredAtlas.textureNamed(name))
            cache[name] = texture
            return texture
        }

        guard NSImage(named: name) != nil else { return nil }
        let texture = PixelScale.nearest(SKTexture(imageNamed: name))
        cache[name] = texture
        return texture
    }
}
