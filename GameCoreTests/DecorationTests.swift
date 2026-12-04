import XCTest
@testable import GameCore

final class DecorationTests: XCTestCase {
    private let start = EngineTestSupport.now

    func testBuyDecorationDeductsCoinsAndPlacesIt() throws {
        let engine = try EngineTestSupport.makeEngine { $0.wallet = 500 }

        let events = try engine.apply(.buyDecoration(itemID: "flower", xPercent: 0.4), now: start).get()

        XCTAssertEqual(engine.state.wallet, 380)
        XCTAssertEqual(engine.state.decorations.count, 1)
        let decoration = try XCTUnwrap(engine.state.decorations.first)
        XCTAssertEqual(decoration.itemID, "flower")
        XCTAssertEqual(decoration.xPercent, 0.4, accuracy: 1e-9)
        XCTAssertTrue(events.contains(.walletChanged))
        XCTAssertTrue(events.contains(.decorationAdded(decoration.id)))
    }

    func testBuyDecorationClampsPosition() throws {
        let engine = try EngineTestSupport.makeEngine { $0.wallet = 500 }

        _ = try engine.apply(.buyDecoration(itemID: "flower", xPercent: -0.5), now: start).get()
        _ = try engine.apply(.buyDecoration(itemID: "flower", xPercent: 1.5), now: start).get()

        XCTAssertEqual(engine.state.decorations.map(\.xPercent), [0, 1])
    }

    func testBuyDecorationRequiresCoins() throws {
        let engine = try EngineTestSupport.makeEngine { $0.wallet = 119 }

        let result = engine.apply(.buyDecoration(itemID: "flower", xPercent: 0.5), now: start)

        guard case let .failure(error) = result else {
            return XCTFail("期望金币不足")
        }
        XCTAssertEqual(error, .notEnoughCoins(required: 120, current: 119))
        XCTAssertTrue(engine.state.decorations.isEmpty)
    }

    func testBuyDecorationRejectsUnknownItem() throws {
        let engine = try EngineTestSupport.makeEngine { $0.wallet = 500 }

        let result = engine.apply(.buyDecoration(itemID: "statue", xPercent: 0.5), now: start)

        guard case let .failure(error) = result else {
            return XCTFail("期望未知装饰")
        }
        XCTAssertEqual(error, .unknownDecoration("statue"))
    }

    func testRemoveDecorationRefundsHalfAndRemovesNewest() throws {
        let engine = try EngineTestSupport.makeEngine { $0.wallet = 500 }
        _ = try engine.apply(.buyDecoration(itemID: "flower", xPercent: 0.2), now: start).get()
        _ = try engine.apply(.buyDecoration(itemID: "flower", xPercent: 0.8), now: start).get()
        let newest = try XCTUnwrap(engine.state.decorations.last)

        let events = try engine.apply(.removeDecoration(itemID: "flower"), now: start).get()

        XCTAssertEqual(engine.state.wallet, 320) // 500 - 120 * 2 + 60
        XCTAssertEqual(engine.state.decorations.count, 1)
        XCTAssertEqual(engine.state.decorations.first?.xPercent ?? -1, 0.2, accuracy: 1e-9)
        XCTAssertTrue(events.contains(.decorationRemoved(newest.id)))
    }

    func testMoveDecorationUpdatesPositionAndClamps() throws {
        let engine = try EngineTestSupport.makeEngine { $0.wallet = 500 }
        _ = try engine.apply(.buyDecoration(itemID: "flower", xPercent: 0.2), now: start).get()
        let decoration = try XCTUnwrap(engine.state.decorations.first)

        let events = try engine.apply(.moveDecoration(id: decoration.id, xPercent: 0.75), now: start).get()
        XCTAssertEqual(engine.state.decorations.first?.xPercent ?? -1, 0.75, accuracy: 1e-9)
        XCTAssertTrue(events.isEmpty)

        _ = try engine.apply(.moveDecoration(id: decoration.id, xPercent: 1.8), now: start).get()
        XCTAssertEqual(engine.state.decorations.first?.xPercent ?? -1, 1, accuracy: 1e-9)
    }

    func testMoveDecorationRequiresExistingID() throws {
        let engine = try EngineTestSupport.makeEngine { $0.wallet = 500 }

        let result = engine.apply(.moveDecoration(id: DecorationID(999), xPercent: 0.5), now: start)

        guard case let .failure(error) = result else {
            return XCTFail("期望找不到装饰")
        }
        XCTAssertEqual(error, .decorationNotFound(DecorationID(999)))
    }

    func testRemoveDecorationRequiresOwned() throws {
        let engine = try EngineTestSupport.makeEngine { $0.wallet = 500 }

        let result = engine.apply(.removeDecoration(itemID: "flower"), now: start)

        guard case let .failure(error) = result else {
            return XCTFail("期望没有可收回的装饰")
        }
        XCTAssertEqual(error, .decorationNotOwned("flower"))
    }
}
