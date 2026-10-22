import XCTest
@testable import GameCore

final class GameEngineGrowthTests: XCTestCase {
    private let start = EngineTestSupport.now

    func testFullnessDecaysOnline() throws {
        let engine = try EngineTestSupport.makeEngine()
        XCTAssertEqual(engine.state.animals[0].fullness, 60)

        _ = engine.tick(now: start.addingTimeInterval(72))
        XCTAssertEqual(engine.state.animals[0].fullness, 59, accuracy: 1e-9)

        _ = engine.tick(now: start.addingTimeInterval(144))
        XCTAssertEqual(engine.state.animals[0].fullness, 58, accuracy: 1e-9)
    }

    func testFullnessNeverGoesNegative() throws {
        let engine = try EngineTestSupport.makeEngine()
        _ = engine.tick(now: start.addingTimeInterval(100_000))
        XCTAssertEqual(engine.state.animals[0].fullness, 0, accuracy: 1e-12)
    }

    func testWellFedBabyGrowsUpFasterAndUnlocksFood() throws {
        let engine = try EngineTestSupport.makeEngine { $0.animals[0].fullness = 100 }
        let baby = engine.state.animals[0]

        let events = engine.tick(now: start.addingTimeInterval(400))

        XCTAssertEqual(engine.state.animals[0].grownSeconds, 600, accuracy: 0.001)
        XCTAssertTrue(engine.isAdult(engine.state.animals[0]))
        XCTAssertEqual(engine.state.adultsRaised, 1)
        XCTAssertTrue(events.contains(.animalGrewUp(baby.id)))
        XCTAssertTrue(events.contains(.unlocksChanged))
    }

    func testNormalFullnessGrowsAtBaseSpeed() throws {
        let engine = try EngineTestSupport.makeEngine { $0.animals[0].fullness = 60 }

        _ = engine.tick(now: start.addingTimeInterval(600))

        XCTAssertEqual(engine.state.animals[0].grownSeconds, 600, accuracy: 0.001)
        XCTAssertTrue(engine.isAdult(engine.state.animals[0]))
    }

    func testHungryBabyDoesNotGrow() throws {
        let engine = try EngineTestSupport.makeEngine { $0.animals[0].fullness = 0 }
        let events = engine.tick(now: start.addingTimeInterval(600))

        XCTAssertEqual(engine.state.animals[0].grownSeconds, 0)
        XCTAssertFalse(engine.isAdult(engine.state.animals[0]))
        XCTAssertFalse(events.contains(.unlocksChanged))
    }

    func testSickBabyDoesNotGrow() throws {
        let engine = try EngineTestSupport.makeEngine {
            $0.animals[0].fullness = 100
            $0.animals[0].health = 40
        }

        _ = engine.tick(now: start.addingTimeInterval(600))

        XCTAssertEqual(engine.state.animals[0].grownSeconds, 0)
    }

    func testAdultDoesNotCountTwice() throws {
        let engine = try EngineTestSupport.makeEngine {
            $0.animals[0].grownSeconds = 600
            $0.animals[0].fullness = 100
        }

        let events = engine.tick(now: start.addingTimeInterval(600))

        XCTAssertEqual(engine.state.animals[0].grownSeconds, 600)
        XCTAssertEqual(engine.state.adultsRaised, 0)
        XCTAssertFalse(events.contains(.animalGrewUp(engine.state.animals[0].id)))
        XCTAssertFalse(events.contains(.unlocksChanged))
    }

    func testTickWithSameOrEarlierTimeDoesNothing() throws {
        let engine = try EngineTestSupport.makeEngine()
        let events = engine.tick(now: start)
        XCTAssertTrue(events.isEmpty)
        XCTAssertEqual(engine.state.animals[0].fullness, 60)
    }
}
