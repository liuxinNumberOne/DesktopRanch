import Foundation

/// SplitMix64：小、快、可复现，适合注入式随机源。
/// 算法固定，单测里有基准值；改实现等于改所有固定种子测试的结果，需同步更新。
public final class SeededRandom: RandomSource {
    private var state: UInt64

    public init(seed: UInt64) {
        state = seed
    }

    public func nextUInt64() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
