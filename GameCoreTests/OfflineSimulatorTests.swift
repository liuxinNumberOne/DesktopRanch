import XCTest
@testable import GameCore

final class OfflineSimulatorTests: XCTestCase {
    private let start = EngineTestSupport.now

    func testNoSettlementWithinThreshold() throws {
        let engine = try EngineTestSupport.makeEngine { $0.wallet = 100; $0.animals[0].grownSeconds = 600 }

        let events = engine.settleOffline(now: start.addingTimeInterval(60))

        XCTAssertTrue(events.isEmpty)
        XCTAssertEqual(engine.state.wallet, 100)
    }

    func testOneHourAdultEarningsAtHalfEfficiency() throws {
        let engine = try adultEngine(wallet: 100)

        let events = engine.settleOffline(now: start.addingTimeInterval(3600))

        XCTAssertEqual(engine.state.wallet, 400)
        XCTAssertEqual(engine.state.lifetimeEarned, 300)
        XCTAssertEqual(engine.state.animals[0].coinProgress, 0, accuracy: 1e-9)
        XCTAssertEqual(engine.state.animals[0].fullness, 100, accuracy: 1e-9)
        guard case let .offlineSettled(summary) = try XCTUnwrap(events.first) else {
            return XCTFail("期望离线结算事件，实际 \(events)")
        }
        XCTAssertEqual(summary.awaySeconds, 3600, accuracy: 1e-9)
        XCTAssertEqual(summary.effectiveSeconds, 3600, accuracy: 1e-9)
        XCTAssertEqual(summary.coinsEarned, 300)
        XCTAssertTrue(summary.grownUpAnimalIDs.isEmpty)
    }

    func testOnlyLastEightHoursCount() throws {
        let engine = try adultEngine(wallet: 100)

        _ = engine.settleOffline(now: start.addingTimeInterval(100 * 3600))

        XCTAssertEqual(engine.state.wallet, 100 + 2400)
    }

    func testBabyGrowsOfflineAndEarnsBabyRate() throws {
        let engine = try EngineTestSupport.makeEngine { state in
            state.wallet = 100
            state.animals[0].fullness = 100
        }
        let animalID = engine.state.animals[0].id

        let events = engine.settleOffline(now: start.addingTimeInterval(400))

        XCTAssertTrue(engine.isAdult(engine.state.animals[0]))
        XCTAssertEqual(engine.state.adultsRaised, 1)
        XCTAssertEqual(engine.state.wallet, 116)
        guard case let .offlineSettled(summary) = try XCTUnwrap(events.first) else {
            return XCTFail("期望离线结算事件")
        }
        XCTAssertEqual(summary.grownUpAnimalIDs, [animalID])
        XCTAssertTrue(events.contains(.unlocksChanged))
    }

    func testHungryBabyDoesNotGrowOffline() throws {
        let engine = try EngineTestSupport.makeEngine { $0.animals[0].fullness = 0 }

        _ = engine.settleOffline(now: start.addingTimeInterval(3600))

        XCTAssertEqual(engine.state.animals[0].grownSeconds, 0)
        XCTAssertEqual(engine.state.adultsRaised, 0)
    }

    func testSickStoppedAnimalEarnsNothing() throws {
        let engine = try EngineTestSupport.makeEngine { state in
            state.wallet = 100
            state.animals[0].fullness = 100
            state.animals[0].health = 10
        }

        _ = engine.settleOffline(now: start.addingTimeInterval(3600))

        XCTAssertEqual(engine.state.wallet, 100)
    }

    func testFullnessDoesNotDecayOffline() throws {
        let engine = try EngineTestSupport.makeEngine { $0.wallet = 100 }

        _ = engine.settleOffline(now: start.addingTimeInterval(3600))

        XCTAssertEqual(engine.state.animals[0].fullness, 60, accuracy: 1e-9)
    }

    private func adultEngine(wallet: Int) throws -> GameEngine {
        try EngineTestSupport.makeEngine { state in
            state.wallet = wallet
            state.animals[0].grownSeconds = 600
            state.animals[0].fullness = 100
        }
    }
}
