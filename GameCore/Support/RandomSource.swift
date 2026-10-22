import Foundation

/// 游戏逻辑的唯一随机源。GameCore 禁止直接调用系统随机数：
/// 生产环境注入系统随机实现，测试注入固定种子实现，规则才可复现。
public protocol RandomSource: AnyObject {
    func nextUInt64() -> UInt64
}

public extension RandomSource {
    /// [0, 1) 均匀分布
    func nextDouble() -> Double {
        Double(nextUInt64() >> 11) * (1.0 / 9_007_199_254_740_992.0)
    }

    /// [lowerBound, upperBound) 均匀分布。拒绝采样而非取模，避免低位偏差。
    func nextInt(in range: Range<Int>) -> Int {
        precondition(!range.isEmpty, "nextInt(in:) 的范围不能为空")
        let count = UInt64(range.count)
        let limit = UInt64.max - UInt64.max % count
        var value = nextUInt64()
        while value >= limit {
            value = nextUInt64()
        }
        return range.lowerBound + Int(value % count)
    }

    /// 按百分数概率命中；percent 超出 0...100 会被夹取
    func chance(percent: Double) -> Bool {
        nextDouble() * 100 < min(max(percent, 0), 100)
    }
}
