import Foundation

/// 单测直接读仓库里的真实 balance.json5，保证配置校验与解码跟着文件走。
enum TestBalance {
    static let fileURL: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("DesktopRanch/Resources/Data/balance.json5")

    static func text() throws -> String {
        try String(contentsOf: fileURL, encoding: .utf8)
    }

    static func data() throws -> Data {
        try Data(contentsOf: fileURL)
    }
}
