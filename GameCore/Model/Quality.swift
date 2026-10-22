import Foundation

/// 品质固定 5 档。倍率、价格与繁育权重来自配置，不写死在枚举里。
public enum Quality: String, Codable, CaseIterable, Hashable, Comparable {
    case common
    case good
    case rare
    case epic
    case rainbow

    /// 1~5 星，顺序即枚举声明顺序
    public var stars: Int {
        (Self.allCases.firstIndex(of: self) ?? 0) + 1
    }

    public static func < (lhs: Quality, rhs: Quality) -> Bool {
        lhs.stars < rhs.stars
    }
}
