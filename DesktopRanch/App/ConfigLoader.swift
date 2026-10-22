import Foundation
import GameCore
import os

struct LoadedGameConfig {
    enum Source: Equatable {
        case builtin
        case external
    }

    let config: GameConfig
    let source: Source
    /// 外部配置存在但无效时的错误信息；调用方可据此提示并继续用内置配置
    let externalError: String?
}

/// 只负责找文件与回退；解码/校验全部交给 GameCore。
final class ConfigLoader {
    private static let logger = Logger(subsystem: "com.kaixin.DesktopRanch", category: "config")

    private let fileManager: FileManager
    private let externalURL: URL

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
        let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        externalURL = support.appendingPathComponent("DesktopRanch/balance.json5")
    }

    func load() throws -> LoadedGameConfig {
        let builtinData = try loadBuiltinData()
        let builtinConfig = try GameConfigDecoder.decode(builtinData)

        guard fileManager.fileExists(atPath: externalURL.path) else {
            return LoadedGameConfig(config: builtinConfig, source: .builtin, externalError: nil)
        }

        do {
            let data = try Data(contentsOf: externalURL)
            let config = try GameConfigDecoder.decode(data)
            Self.logger.info("使用外部配置：\(self.externalURL.path, privacy: .public)")
            return LoadedGameConfig(config: config, source: .external, externalError: nil)
        } catch {
            let message = String(describing: error)
            Self.logger.error("外部配置无效，回退内置：\(message, privacy: .public)")
            return LoadedGameConfig(config: builtinConfig, source: .builtin, externalError: message)
        }
    }

    private func loadBuiltinData() throws -> Data {
        guard let url = Bundle.main.url(forResource: "balance", withExtension: "json5") else {
            throw ConfigError.malformed("内置 balance.json5 缺失（Bundle 根目录）")
        }
        return try Data(contentsOf: url)
    }
}
