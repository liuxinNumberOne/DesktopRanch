import Foundation

public struct SaveFile: Codable, Equatable {
    public let schemaVersion: Int
    public let savedAt: Date
    public let state: GameState

    public init(schemaVersion: Int, savedAt: Date, state: GameState) {
        self.schemaVersion = schemaVersion
        self.savedAt = savedAt
        self.state = state
    }
}

public enum SaveError: Error, Equatable, CustomStringConvertible {
    case unsupportedSchemaVersion(Int)
    case malformed(String)

    public var description: String {
        switch self {
        case let .unsupportedSchemaVersion(version):
            return "存档 schemaVersion \(version) 不受支持（当前 \(SaveCodec.currentSchemaVersion)）"
        case let .malformed(message):
            return message
        }
    }
}

/// 纯函数式存档编解码：不碰文件系统，写入/备份由 App 层 Persistence 负责。
/// 日期统一 ISO8601（带毫秒），方便人读与排障。
public enum SaveCodec {
    /// v2：移除繁育（GameState.breeding / AnimalState.breedFatigueUntil）
    /// v3：新增装饰（GameState.decorations）
    /// v4：僵尸改名鲸鱼（AnimalState.speciesID "zombie" → "whale"）
    public static let currentSchemaVersion = 4

    public static func encode(_ state: GameState, savedAt: Date) throws -> Data {
        let file = SaveFile(schemaVersion: currentSchemaVersion, savedAt: savedAt, state: state)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(iso8601String(from: date))
        }
        return try encoder.encode(file)
    }

    public static func decode(_ data: Data) throws -> SaveFile {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            guard let date = parseISO8601(string) else {
                throw SaveError.malformed("无法解析日期 \(string)")
            }
            return date
        }

        struct Header: Decodable {
            let schemaVersion: Int
        }

        do {
            let header = try decoder.decode(Header.self, from: data)
            guard header.schemaVersion <= currentSchemaVersion else {
                throw SaveError.unsupportedSchemaVersion(header.schemaVersion)
            }
            let payload = header.schemaVersion == currentSchemaVersion
                ? data
                : try migrate(data, from: header.schemaVersion)
            return try decoder.decode(SaveFile.self, from: payload)
        } catch let error as SaveError {
            throw error
        } catch {
            throw SaveError.malformed("存档解析失败：\(describe(error))")
        }
    }

    /// 逐级迁移：把旧版存档 JSON 升级到当前 schemaVersion。
    /// v1 → v2：删除已移除的繁育字段（JSONDecoder 本身会忽略未知键，这里显式清掉以保持存档干净）。
    /// v2 → v3：补空装饰数组。
    /// v3 → v4：物种 id 改名，旧档动物跟着换皮。
    private static func migrate(_ data: Data, from version: Int) throws -> Data {
        guard var object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw SaveError.malformed("存档不是 JSON 对象")
        }

        var current = version
        while current < currentSchemaVersion {
            switch current {
            case 1:
                removeLegacyBreedingKeys(from: &object)
                current = 2
            case 2:
                addEmptyDecorations(to: &object)
                current = 3
            case 3:
                renameSpecies(from: &object)
                current = 4
            default:
                throw SaveError.unsupportedSchemaVersion(current)
            }
        }

        object["schemaVersion"] = currentSchemaVersion
        return try JSONSerialization.data(withJSONObject: object)
    }

    /// "zombie" 已从配置移除，重命名为 "whale"；其余物种 id 不动。
    private static func renameSpecies(from object: inout [String: Any]) {
        guard var state = object["state"] as? [String: Any],
              var animals = state["animals"] as? [[String: Any]] else { return }
        for index in animals.indices {
            if animals[index]["speciesID"] as? String == "zombie" {
                animals[index]["speciesID"] = "whale"
            }
        }
        state["animals"] = animals
        object["state"] = state
    }

    private static func addEmptyDecorations(to object: inout [String: Any]) {
        guard var state = object["state"] as? [String: Any] else { return }
        if state["decorations"] == nil {
            state["decorations"] = []
        }
        object["state"] = state
    }

    private static func removeLegacyBreedingKeys(from object: inout [String: Any]) {
        guard var state = object["state"] as? [String: Any] else { return }
        state.removeValue(forKey: "breeding")
        if var animals = state["animals"] as? [[String: Any]] {
            for index in animals.indices {
                animals[index].removeValue(forKey: "breedFatigueUntil")
            }
            state["animals"] = animals
        }
        object["state"] = state
    }

    private static func iso8601String(from date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }

    private static func parseISO8601(_ string: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: string)
    }

    private static func describe(_ error: Error) -> String {
        guard let decodingError = error as? DecodingError else {
            return String(describing: error)
        }
        switch decodingError {
        case let .keyNotFound(key, context):
            return "缺少字段 \(path(context.codingPath + [key]))"
        case let .typeMismatch(_, context):
            return "字段类型错误 \(path(context.codingPath))"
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
