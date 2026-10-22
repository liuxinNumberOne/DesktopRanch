import Foundation

/// 生产环境随机源：把系统 CSPRNG 包成注入接口，GameCore 代码不直接调用全局随机数。
public final class SystemRandomSource: RandomSource {
    private var generator = SystemRandomNumberGenerator()

    public init() {}

    public func nextUInt64() -> UInt64 {
        generator.next()
    }
}
