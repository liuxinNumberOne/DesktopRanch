import Foundation

/// 从 balance.json5 的字节解码出校验过的 GameConfig。
/// JSON5（注释、无引号键、尾逗号）由 Foundation 自带的 `allowsJSON5` 处理，macOS 12 起可用。
public enum GameConfigDecoder {
    public static func decode(_ data: Data) throws -> GameConfig {
        let decoder = JSONDecoder()
        decoder.allowsJSON5 = true

        let document: BalanceDocument
        do {
            document = try decoder.decode(BalanceDocument.self, from: data)
        } catch {
            throw ConfigError.malformed("配置解析失败：\(describe(error))")
        }

        guard document.version == 4 else {
            throw ConfigError.unsupportedVersion(document.version)
        }

        try ConfigValidator.validate(document)
        return try ConfigMapper.map(document)
    }

    private static func describe(_ error: Error) -> String {
        guard let decodingError = error as? DecodingError else {
            return String(describing: error)
        }
        switch decodingError {
        case let .keyNotFound(key, context):
            return "缺少字段 \(path(context.codingPath + [key]))"
        case let .typeMismatch(_, context):
            return "字段类型错误 \(path(context.codingPath))：\(context.debugDescription)"
        case let .valueNotFound(_, context):
            return "字段缺失 \(path(context.codingPath))"
        case let .dataCorrupted(context):
            return "格式错误 \(path(context.codingPath))：\(context.debugDescription)"
        @unknown default:
            return String(describing: error)
        }
    }

    private static func path(_ keys: [CodingKey]) -> String {
        var result = ""
        for key in keys {
            if let index = key.intValue {
                result += "[\(index)]"
            } else {
                result += result.isEmpty ? key.stringValue : ".\(key.stringValue)"
            }
        }
        return result.isEmpty ? "(根)" : result
    }
}
