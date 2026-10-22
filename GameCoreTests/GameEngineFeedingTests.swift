import XCTest
@testable import GameCore

final class GameEngineFeedingTests: XCTestCase {
    private let start = EngineTestSupport.now

    func testDropFoodDeductsCoinsAndAssignsToHungriest() throws {
        let engine = try EngineTestSupport.makeEngine { $0.wallet = 100 }
        let starter = engine.state.animals[0]

        let events = try engine.apply(.dropFood(itemID: "carrot"), now: start).get()

        XCTAssertEqual(engine.state.wallet, 95)
        XCTAssertEqual(engine.state.groundItems.count, 1)
        let food = try XCTUnwrap(engine.state.groundItems.first)
        guard case let .food(itemID, assignedTo, eatAt) = food.kind else {
            return XCTFail("期望食物，实际 \(food.kind)")
        }
        XCTAssertEqual(itemID, "carrot")
        XCTAssertEqual(assignedTo, starter.id)
        XCTAssertEqual(eatAt, start.addingTimeInterval(3))
        XCTAssertTrue(events.contains(.foodAssigned(food.id, to: starter.id)))
        XCTAssertTrue(events.contains(.walletChanged))
        XCTAssertTrue(events.contains(.groundItemSpawned(food.id)))
    }

    func testFoodIsEatenAfterDelay() throws {
        let engine = try EngineTestSupport.makeEngine { $0.wallet = 100 }
        try engine.apply(.dropFood(itemID: "carrot"), now: start).get()
        let foodID = try XCTUnwrap(engine.state.groundItems.first?.id)

        let events = engine.tick(now: start.addingTimeInterval(3))

        XCTAssertEqual(engine.state.animals[0].fullness, 68 - 3 * (100.0 / 7200.0), accuracy: 1e-9)
        XCTAssertTrue(engine.state.groundItems.isEmpty)
        XCTAssertTrue(events.contains(.foodEaten(foodID, by: engine.state.animals[0].id)))
        XCTAssertTrue(events.contains(.groundItemRemoved(foodID)))
    }

    func testFoodStaysOnGroundWhenNoAnimalIsHungry() throws {
        let engine = try EngineTestSupport.makeEngine {
            $0.wallet = 100
            $0.animals[0].fullness = 95
        }

        let events = try engine.apply(.dropFood(itemID: "carrot"), now: start).get()
        let food = try XCTUnwrap(engine.state.groundItems.first)
        guard case let .food(_, assignedTo, _) = food.kind else {
            return XCTFail("期望食物")
        }
        XCTAssertNil(assignedTo)
        XCTAssertFalse(events.contains(where: { if case .foodAssigned = $0 { return true }; return false }))

        _ = engine.tick(now: start.addingTimeInterval(1))
        guard case let .food(_, stillAssigned, _) = engine.state.groundItems[0].kind else {
            return XCTFail("期望食物")
        }
        XCTAssertNil(stillAssigned)
    }

    func testUnassignedFoodGetsAssignedOnLaterTick() throws {
        let foodID = GroundItemID(100)
        let engine = try EngineTestSupport.makeEngine { state in
            state.animals[0].fullness = 50
            state.nextEntityID = 200
            state.groundItems = [GroundItem(id: foodID,
                                            kind: .food(itemID: "carrot", assignedTo: nil, eatAt: nil),
                                            spawnedAt: EngineTestSupport.now)]
        }

        let events = engine.tick(now: start.addingTimeInterval(1))

        XCTAssertTrue(events.contains(.foodAssigned(foodID, to: engine.state.animals[0].id)))
        guard case let .food(_, assignedTo, eatAt) = engine.state.groundItems[0].kind else {
            return XCTFail("期望食物")
        }
        XCTAssertEqual(assignedTo, engine.state.animals[0].id)
        XCTAssertEqual(eatAt, start.addingTimeInterval(4))
    }

    func testDropFoodRejectsGroundCapAndBadItems() throws {
        let fullGround = try EngineTestSupport.makeEngine { state in
            state.wallet = 1_000
            state.nextEntityID = 1_000
            state.groundItems = (0..<12).map { index in
                GroundItem(id: GroundItemID(UInt64(index)),
                           kind: .food(itemID: "carrot", assignedTo: nil, eatAt: nil),
                           spawnedAt: EngineTestSupport.now)
            }
        }
        XCTAssertEqual(fullGround.apply(.dropFood(itemID: "carrot"), now: start).failureError,
                       .foodGroundFull)
        XCTAssertEqual(fullGround.state.wallet, 1_000)

        let engine = try EngineTestSupport.makeEngine { $0.wallet = 100 }
        XCTAssertEqual(engine.apply(.dropFood(itemID: "alfalfa"), now: start).failureError,
                       .itemNotUnlocked("alfalfa"))
        XCTAssertEqual(engine.apply(.dropFood(itemID: "medicine"), now: start).failureError,
                       .itemNotFood("medicine"))
        XCTAssertEqual(engine.apply(.dropFood(itemID: "nope"), now: start).failureError,
                       .unknownItem("nope"))

        let poor = try EngineTestSupport.makeEngine { $0.wallet = 0 }
        XCTAssertEqual(poor.apply(.dropFood(itemID: "carrot"), now: start).failureError,
                       .notEnoughCoins(required: 5, current: 0))
    }
}

private extension Result {
    var failureError: Failure? {
        if case let .failure(error) = self { return error }
        return nil
    }
}
