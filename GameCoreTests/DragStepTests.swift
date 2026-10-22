import XCTest
@testable import GameCore

final class DragStepTests: XCTestCase {
    private let start = EngineTestSupport.now

    func testDragStepMovesCoinFromBagToGround() throws {
        let engine = try makeEngine(adult: true, storedCoins: 20, wallet: 0)
        let animalID = engine.state.animals[0].id

        // 兔子成年单次产币 5，5% = 0.25 → 取 1
        let events = try engine.apply(.dragStep(animalID), now: start).get()

        XCTAssertEqual(engine.state.animals[0].storedCoins, 19)
        let coin = try XCTUnwrap(engine.state.groundItems.first)
        guard case let .coin(value) = coin.kind else {
            return XCTFail("期望金币，实际 \(coin.kind)")
        }
        XCTAssertEqual(value, 1)
        XCTAssertTrue(events.contains(.animalStatusChanged(animalID)))
        XCTAssertTrue(events.contains(.groundItemSpawned(coin.id)))
    }

    func testDragStepValueScalesWithPayout() throws {
        // 狐狸成年单次产币 24，5% = 1.2 → 取 1；品质优良 31.2 → 1.56 → 2
        var state = try EngineTestSupport.makeState()
        let old = state.animals[0]
        state.animals[0] = AnimalState(id: old.id,
                                       speciesID: "fox",
                                       quality: .good,
                                       name: old.name,
                                       grownSeconds: 2400,
                                       fullness: 100,
                                       storedCoins: 50)
        let engine = try EngineTestSupport.makeEngine(state: state)

        try engine.apply(.dragStep(old.id), now: start).get()

        let coin = try XCTUnwrap(engine.state.groundItems.first)
        guard case let .coin(value) = coin.kind else {
            return XCTFail("期望金币")
        }
        XCTAssertEqual(value, 2)
        XCTAssertEqual(engine.state.animals[0].storedCoins, 48)
    }

    func testDragStepTakesRemainingWhenBagIsSmall() throws {
        let engine = try makeEngine(adult: true, storedCoins: 1, wallet: 0)
        let animalID = engine.state.animals[0].id

        try engine.apply(.dragStep(animalID), now: start).get()

        XCTAssertEqual(engine.state.animals[0].storedCoins, 0)
        let coin = try XCTUnwrap(engine.state.groundItems.first)
        guard case let .coin(value) = coin.kind else {
            return XCTFail("期望金币")
        }
        XCTAssertEqual(value, 1)
    }

    func testDragStepDoesNothingWhenBagIsEmpty() throws {
        let engine = try makeEngine(adult: true, storedCoins: 0, wallet: 0)
        let animalID = engine.state.animals[0].id

        let events = try engine.apply(.dragStep(animalID), now: start).get()

        XCTAssertTrue(events.isEmpty)
        XCTAssertTrue(engine.state.groundItems.isEmpty)
    }

    func testDragStepKeepsTotalValue() throws {
        let engine = try makeEngine(adult: true, storedCoins: 20, wallet: 0)
        let animalID = engine.state.animals[0].id

        for _ in 0..<10 {
            try engine.apply(.dragStep(animalID), now: start).get()
        }

        let groundTotal = engine.state.groundItems.reduce(0) { total, item in
            if case let .coin(value) = item.kind { return total + value }
            return total
        }
        XCTAssertEqual(engine.state.animals[0].storedCoins + groundTotal, 20)
    }

    func testDragStepRejectsUnknownAnimal() throws {
        let engine = try makeEngine(adult: true, storedCoins: 5, wallet: 0)

        let result = engine.apply(.dragStep(AnimalID(999)), now: start)
        guard case let .failure(error) = result else {
            return XCTFail("期望失败")
        }
        XCTAssertEqual(error, .unknownAnimal(AnimalID(999)))
    }

    private func makeEngine(adult: Bool, storedCoins: Int, wallet: Int) throws -> GameEngine {
        var state = try EngineTestSupport.makeState()
        state.wallet = wallet
        state.animals[0].grownSeconds = adult ? 600 : 0
        state.animals[0].fullness = 100
        state.animals[0].storedCoins = storedCoins
        return try EngineTestSupport.makeEngine(state: state)
    }
}
