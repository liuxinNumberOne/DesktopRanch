import CoreGraphics

/// 牧场条内部的几何：草地贴底，右侧小屋固定宽度，动物活动区不含小屋。
enum RanchLayout {
    static let groundHeight: CGFloat = 3 * PixelScale.unit
    static let groundEdgeHeight: CGFloat = PixelScale.unit
    static let houseWidth: CGFloat = 72
    static let sideMargin: CGFloat = 8
    static let houseInset: CGFloat = 4

    static func houseRect(in size: CGSize) -> CGRect {
        CGRect(x: size.width - houseWidth - houseInset,
               y: houseInset,
               width: houseWidth,
               height: max(size.height - houseInset * 2, 0))
    }

    static func activityRect(in size: CGSize) -> CGRect {
        let house = houseRect(in: size)
        let width = max(house.minX - sideMargin * 2, 0)
        return CGRect(x: sideMargin, y: groundHeight, width: width, height: max(size.height - groundHeight, 0))
    }

    static func groundTop(in size: CGSize) -> CGFloat {
        groundHeight
    }
}
