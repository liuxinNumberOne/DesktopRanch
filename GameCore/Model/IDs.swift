import Foundation

/// 动物与地面物品共用的自增 id（UInt64），以单值编码进 JSON。
public struct AnimalID: RawRepresentable, Codable, Hashable, Comparable, CustomStringConvertible {
    public let rawValue: UInt64

    public init(rawValue: UInt64) {
        self.rawValue = rawValue
    }

    public init(_ rawValue: UInt64) {
        self.rawValue = rawValue
    }

    public init(from decoder: Decoder) throws {
        rawValue = try decoder.singleValueContainer().decode(UInt64.self)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    public var description: String { "animal#\(rawValue)" }

    public static func < (lhs: AnimalID, rhs: AnimalID) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

public struct GroundItemID: RawRepresentable, Codable, Hashable, Comparable, CustomStringConvertible {
    public let rawValue: UInt64

    public init(rawValue: UInt64) {
        self.rawValue = rawValue
    }

    public init(_ rawValue: UInt64) {
        self.rawValue = rawValue
    }

    public init(from decoder: Decoder) throws {
        rawValue = try decoder.singleValueContainer().decode(UInt64.self)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    public var description: String { "item#\(rawValue)" }

    public static func < (lhs: GroundItemID, rhs: GroundItemID) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

public struct DecorationID: RawRepresentable, Codable, Hashable, Comparable, CustomStringConvertible {
    public let rawValue: UInt64

    public init(rawValue: UInt64) {
        self.rawValue = rawValue
    }

    public init(_ rawValue: UInt64) {
        self.rawValue = rawValue
    }

    public init(from decoder: Decoder) throws {
        rawValue = try decoder.singleValueContainer().decode(UInt64.self)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    public var description: String { "decor#\(rawValue)" }

    public static func < (lhs: DecorationID, rhs: DecorationID) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}
