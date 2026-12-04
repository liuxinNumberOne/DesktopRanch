import XCTest
@testable import GameCore

final class SaveCodecTests: XCTestCase {
    func testRoundTripPreservesState() throws {
        var state = try EngineTestSupport.makeState()
        state.wallet = 321
        state.lifetimeEarned = 123
        state.animals[0].storedCoins = 12
        state.animals[0].petBuffUntil = Date(timeIntervalSince1970: 1_700_000_500)
        state.groundItems = [GroundItem(id: GroundItemID(50),
                                        kind: .coin(value: 3),
                                        spawnedAt: Date(timeIntervalSince1970: 1_700_000_100))]
        state.decorations = [DecorationState(id: DecorationID(60), itemID: "flower", xPercent: 0.25)]
        let savedAt = Date(timeIntervalSince1970: 1_700_000_123)

        let data = try SaveCodec.encode(state, savedAt: savedAt)
        let file = try SaveCodec.decode(data)

        XCTAssertEqual(file.schemaVersion, SaveCodec.currentSchemaVersion)
        XCTAssertEqual(file.savedAt, savedAt)
        XCTAssertEqual(file.state, state)
    }

    func testEncodedJSONIsReadableAndVersioned() throws {
        let data = try SaveCodec.encode(EngineTestSupport.makeState(), savedAt: EngineTestSupport.now)
        let text = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertTrue(text.contains("\"schemaVersion\""))
        XCTAssertTrue(text.contains("\"savedAt\""))
        XCTAssertTrue(text.contains("2023-11-14T"), text)
    }

    func testFutureSchemaVersionIsRejectedCleanly() throws {
        let data = try SaveCodec.encode(EngineTestSupport.makeState(), savedAt: EngineTestSupport.now)
        var object = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        object["schemaVersion"] = SaveCodec.currentSchemaVersion + 1
        let modified = try JSONSerialization.data(withJSONObject: object)

        XCTAssertThrowsError(try SaveCodec.decode(modified)) { error in
            XCTAssertEqual(error as? SaveError, .unsupportedSchemaVersion(SaveCodec.currentSchemaVersion + 1))
        }
    }

    /// v1 存档里还有繁育字段；迁移到 v2 后应能正常读取，且不再带繁育数据
    func testMigratesV1SaveAndDropsBreedingKeys() throws {
        let state = try EngineTestSupport.makeState()
        let data = try SaveCodec.encode(state, savedAt: EngineTestSupport.now)
        var object = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        object["schemaVersion"] = 1

        var legacyState = try XCTUnwrap(object["state"] as? [String: Any])
        legacyState["breeding"] = NSNull()
        var animals = try XCTUnwrap(legacyState["animals"] as? [[String: Any]])
        for index in animals.indices {
            animals[index]["breedFatigueUntil"] = NSNull()
        }
        legacyState["animals"] = animals
        object["state"] = legacyState
        let legacyData = try JSONSerialization.data(withJSONObject: object)

        let file = try SaveCodec.decode(legacyData)

        XCTAssertEqual(file.schemaVersion, SaveCodec.currentSchemaVersion)
        XCTAssertEqual(file.state, state)

        let reencoded = try JSONSerialization.jsonObject(with: try SaveCodec.encode(file.state, savedAt: file.savedAt))
        let reencodedState = try XCTUnwrap((reencoded as? [String: Any])?["state"] as? [String: Any])
        XCTAssertNil(reencodedState["breeding"])
    }

    func testGarbageIsRejected() {
        XCTAssertThrowsError(try SaveCodec.decode(Data("not a save".utf8))) { error in
            guard case SaveError.malformed = error else {
                return XCTFail("期望 malformed，实际 \(error)")
            }
        }
    }

    /// v2 存档没有 decorations 字段；迁移到 v3 后应补空数组并能正常读取
    func testMigratesV2SaveAndAddsEmptyDecorations() throws {
        let state = try EngineTestSupport.makeState()
        let data = try SaveCodec.encode(state, savedAt: EngineTestSupport.now)
        var object = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        object["schemaVersion"] = 2

        var legacyState = try XCTUnwrap(object["state"] as? [String: Any])
        legacyState.removeValue(forKey: "decorations")
        object["state"] = legacyState
        let legacyData = try JSONSerialization.data(withJSONObject: object)

        let file = try SaveCodec.decode(legacyData)

        XCTAssertEqual(file.schemaVersion, SaveCodec.currentSchemaVersion)
        XCTAssertTrue(file.state.decorations.isEmpty)
        XCTAssertEqual(file.state, state)
    }

    /// v3 存档里的僵尸在迁移到 v4 后应改名为鲸鱼，其余物种 id 不动
    func testMigratesV3SaveAndRenamesZombieToWhale() throws {
        let state = try EngineTestSupport.makeState()
        let data = try SaveCodec.encode(state, savedAt: EngineTestSupport.now)
        var object = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        object["schemaVersion"] = 3

        var legacyState = try XCTUnwrap(object["state"] as? [String: Any])
        var animals = try XCTUnwrap(legacyState["animals"] as? [[String: Any]])
        var zombie = animals[0]
        zombie["speciesID"] = "zombie"
        var rabbit = animals[0]
        rabbit["speciesID"] = "rabbit"
        animals = [zombie, rabbit]
        legacyState["animals"] = animals
        object["state"] = legacyState
        let legacyData = try JSONSerialization.data(withJSONObject: object)

        let file = try SaveCodec.decode(legacyData)

        XCTAssertEqual(file.schemaVersion, SaveCodec.currentSchemaVersion)
        XCTAssertEqual(file.state.animals[0].speciesID, "whale")
        XCTAssertEqual(file.state.animals[1].speciesID, "rabbit")
    }
}
