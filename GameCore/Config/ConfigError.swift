import Foundation

public enum ConfigError: Error, Equatable, CustomStringConvertible {
    /// 配置校验失败；path 使用 JSON 路径（如 `animals[2].growthMinutes`）
    case invalid(path: String, reason: String)
    case unsupportedVersion(Int)
    case malformed(String)

    public var description: String {
        switch self {
        case let .invalid(path, reason):
            return "\(path) \(reason)"
        case let .unsupportedVersion(version):
            return "version \(version) 不受支持（当前仅支持 1）"
        case let .malformed(message):
            return message
        }
    }
}
