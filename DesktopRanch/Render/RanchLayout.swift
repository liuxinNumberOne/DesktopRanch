import CoreGraphics

/// 牧场条内部的几何：草与动物脚底贴屏幕底边，右侧小屋固定宽度，动物活动区不含小屋。
enum RanchLayout {
    /// 设计基准高度；牧场高度设置（100/120/150）都按它等比缩放草、路灯、小屋。
    static let baseHeight: CGFloat = 120
    /// 脚底基准线（草、动物共用）。原先用实心绿条顶当地面，动物会站在草上方。
    static let groundHeight: CGFloat = 0
    /// 仅作极薄泥土暗示（可选视觉），不抬高脚底。
    static let soilHeight: CGFloat = 2
    /// 房子贴图设计高度 = 基准高的 0.7（用户指定：小屋高占牧场高度 70%）
    static let houseDesignHeight: CGFloat = baseHeight * 0.7
    /// 房子贴图宽高比（house.png 为 286×189）；贴图更换时需同步此值
    static let houseTextureAspect: CGFloat = 286.0 / 189.0
    /// 房子设计宽度由高度与贴图宽高比推得，保证贴图按高度撑满且不变形
    static var houseWidth: CGFloat { houseDesignHeight * houseTextureAspect }
    /// 路灯贴图设计高度 = 基准高的 0.45（用户指定）
    static let lampDesignHeight: CGFloat = baseHeight * 0.45
    static let lampWidth: CGFloat = 24
    static let sideMargin: CGFloat = 8
    /// 小屋距屏幕右边缘的水平缩进；竖直方向贴地（y=0，与草、路灯同一基准线）
    static let houseInset: CGFloat = 4
    /// 小屋节点名义高度：即房子贴图设计高度，仅作贴图缩放的高度上限与无贴图时的回退背景
    static let houseBaseHeight: CGFloat = houseDesignHeight

    /// 牧场高度相对基准的缩放系数
    static func scale(in size: CGSize) -> CGFloat {
        max(size.height, 1) / baseHeight
    }

    static func soilHeight(in size: CGSize) -> CGFloat {
        soilHeight * scale(in: size)
    }

    static func houseRect(in size: CGSize) -> CGRect {
        let s = scale(in: size)
        let width = houseWidth * s
        return CGRect(x: size.width - width - houseInset * s,
                      y: 0,
                      width: width,
                      height: houseBaseHeight * s)
    }

    static func activityRect(in size: CGSize) -> CGRect {
        let house = houseRect(in: size)
        // 动物活动区不含路灯与小屋（GDD D10），两侧各留 sideMargin。
        let s = scale(in: size)
        let minX = (lampWidth + sideMargin) * s
        let width = max(house.minX - minX - sideMargin * s, 0)
        return CGRect(x: minX, y: 0, width: width, height: max(size.height, 0))
    }

    static func groundTop(in size: CGSize) -> CGFloat {
        groundHeight
    }
}
