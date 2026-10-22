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
        object["schemaVersion"] = 2
        let modified = try JSONSerialization.data(withJSONObject: object)

        XCTAssertThrowsError(try SaveCodec.decode(modified)) { error in
            XCTAssertEqual(error as? SaveError, .unsupportedSchemaVersion(2))
        }
    }

    func testGarbageIsRejected() {
        XCTAssertThrowsError(try SaveCodec.decode(Data("not a save".utf8))) { error in
            guard case SaveError.malformed = error else {
                return XCTFail("期望 malformed，实际 \(error)")
            }
        }
    }
}
