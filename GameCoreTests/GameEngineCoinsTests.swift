import XCTest
@testable import GameCore

final class GameEngineCoinsTests: XCTestCase {
    private let start = EngineTestSupport.now

    func testAdultProducesCoinsIntoBag() throws {
        let engine = try makeEngine(adult: true, fullness: 100, wallet: 100)

        let events = engine.tick(now: start.addingTimeInterval(30))

        XCTAssertEqual(engine.state.animals[0].storedCoins, 5)
        XCTAssertEqual(engine.state.animals[0].coinProgress, 0, accuracy: 1e-9)
        XCTAssertTrue(engine.state.groundItems.isEmpty)
        XCTAssertTrue(events.contains(.animalStatusChanged(engine.state.animals[0].id)))
    }

    func testBabyProducesHalfAndCarriesRemainder() throws {
        let engine = try makeEngine(adult: false, fullness: 60, wallet: 100)

        _ = engine.tick(now: start.addingTimeInterval(30))
        XCTAssertEqual(engine.state.animals[0].storedCoins, 2)
        XCTAssertEqual(engine.state.animals[0].coinRemainder, 0.5, accuracy: 1e-9)

        _ = engine.tick(now: start.addingTimeInterval(60))
        XCTAssertEqual(engine.state.animals[0].storedCoins, 5)
        XCTAssertEqual(engine.state.animals[0].coinRemainder, 0, accuracy: 1e-9)
    }

    func testQualityMultiplierApplies() throws {
        var state = try EngineTestSupport.makeState()
        let old = state.animals[0]
        state.animals[0] = AnimalState(id: old.id,
                                       speciesID: old.speciesID,
                                       quality: .good,
                                       name: old.name,
                                       grownSeconds: 600,
                                       fullness: 100)
        let engine = try EngineTestSupport.makeEngine(state: state)

        _ = engine.tick(now: start.addingTimeInterval(30))

        XCTAssertEqual(engine.state.animals[0].storedCoins, 6)
        XCTAssertEqual(engine.state.animals[0].coinRemainder, 0.5, accuracy: 1e-9)
        XCTAssertEqual(engine.bagCapacity(for: engine.state.animals[0]), 65)
    }

    func testFullBagOverflowsToGround() throws {
        let engine = try makeEngine(adult: true, fullness: 100, wallet: 100) { state in
            state.animals[0].storedCoins = 48
        }

        let events = engine.tick(now: start.addingTimeInterval(30))

        XCTAssertEqual(engine.state.animals[0].storedCoins, 50)
        let coin = try XCTUnwrap(engine.state.groundItems.first)
        guard case let .coin(value) = coin.kind else {
            return XCTFail("期望金币，实际 \(coin.kind)")
        }
        XCTAssertEqual(value, 3)
        XCTAssertTrue(events.contains(.groundItemSpawned(coin.id)))
    }

    func testGroundCoinCapAutoCollectsOldest() throws {
        let engine = try makeEngine(adult: true, fullness: 100, wallet: 0) { state in
            state.animals[0].storedCoins = 50
            state.nextEntityID = 1_000
            state.groundItems = (0..<30).map { index in
                GroundItem(id: GroundItemID(UInt64(index)),
                           kind: .coin(value: 1),
                           spawnedAt: EngineTestSupport.now)
            }
        }

        let events = engine.tick(now: start.addingTimeInterval(30))

        XCTAssertEqual(engine.state.wallet, 1)
        XCTAssertEqual(engine.state.lifetimeEarned, 1)
        XCTAssertEqual(engine.state.groundItems.count, 30)
        XCTAssertTrue(events.contains(.walletChanged))
        XCTAssertTrue(events.contains(.groundItemRemoved(GroundItemID(0))))
        XCTAssertTrue(events.contains(where: { if case .groundItemSpawned = $0 { return true }; return false }))
    }

    func testPickUpCoinAddsToWallet() throws {
        let coinID = GroundItemID(100)
        let engine = try EngineTestSupport.makeEngine { state in
            state.wallet = 100
            state.nextEntityID = 200
            state.groundItems = [GroundItem(id: coinID, kind: .coin(value: 7), spawnedAt: EngineTestSupport.now)]
        }

        let events = try engine.apply(.pickUp(coinID), now: start).get()

        XCTAssertEqual(engine.state.wallet, 107)
        XCTAssertEqual(engine.state.lifetimeEarned, 7)
        XCTAssertTrue(engine.state.groundItems.isEmpty)
        XCTAssertTrue(events.contains(.walletChanged))
        XCTAssertTrue(events.contains(.groundItemRemoved(coinID)))
    }

    func testPickUpNonCoinFails() throws {
        let foodID = GroundItemID(100)
        let engine = try EngineTestSupport.makeEngine { state in
            state.groundItems = [GroundItem(id: foodID,
                                            kind: .food(itemID: "carrot", assignedTo: nil, eatAt: nil),
                                            spawnedAt: EngineTestSupport.now)]
        }

        XCTAssertEqual(engine.apply(.pickUp(foodID), now: start).failureError,
                       .groundItemNotCollectable(foodID))
        XCTAssertEqual(engine.apply(.pickUp(GroundItemID(999)), now: start).failureError,
                       .groundItemNotFound(GroundItemID(999)))
    }

    func testTapAnimalCollectsBagAndAppliesPetBuff() throws {
        let engine = try makeEngine(adult: true, fullness: 100, wallet: 100) { state in
            state.animals[0].storedCoins = 12
        }

        let events = try engine.apply(.tapAnimal(engine.state.animals[0].id), now: start).get()

        XCTAssertEqual(engine.state.wallet, 112)
        XCTAssertEqual(engine.state.lifetimeEarned, 12)
        XCTAssertEqual(engine.state.animals[0].storedCoins, 0)
        XCTAssertEqual(engine.state.animals[0].petBuffUntil, start.addingTimeInterval(300))
        XCTAssertTrue(events.contains(.walletChanged))
        XCTAssertTrue(events.contains(.animalPetted(engine.state.animals[0].id)))
    }

    func testTapAnimalWithoutCoinsStillPets() throws {
        let engine = try makeEngine(adult: true, fullness: 100, wallet: 100)
        let events = try engine.apply(.tapAnimal(engine.state.animals[0].id), now: start).get()

        XCTAssertEqual(engine.state.wallet, 100)
        XCTAssertTrue(events.contains(.animalPetted(engine.state.animals[0].id)))
        XCTAssertFalse(events.contains(.walletChanged))
    }

    func testPetBuffRaisesNextPayout() throws {
        var state = try EngineTestSupport.makeState()
        let old = state.animals[0]
        state.animals[0] = AnimalState(id: old.id,
                                       speciesID: "cat",
                                       quality: .common,
                                       name: old.name,
                                       grownSeconds: 1200,
                                       fullness: 100,
                                       petBuffUntil: start.addingTimeInterval(300))
        let engine = try EngineTestSupport.makeEngine(state: state)

        _ = engine.tick(now: start.addingTimeInterval(30))

        XCTAssertEqual(engine.state.animals[0].storedCoins, 12)
        XCTAssertEqual(engine.state.animals[0].coinRemainder, 0.1, accuracy: 1e-9)
    }

    func testSickAnimalProducesHalfAndStoppedAnimalProducesNothing() throws {
        let sick = try makeEngine(adult: true, fullness: 100, health: 40, wallet: 100)
        _ = sick.tick(now: start.addingTimeInterval(30))
        XCTAssertEqual(sick.state.animals[0].storedCoins, 2)

        let stopped = try makeEngine(adult: true, fullness: 100, health: 10, wallet: 100)
        let events = stopped.tick(now: start.addingTimeInterval(30))
        XCTAssertEqual(stopped.state.animals[0].storedCoins, 0)
        XCTAssertFalse(events.contains(.animalStatusChanged(stopped.state.animals[0].id)))
    }

    // MARK: - Helpers

    private func makeEngine(adult: Bool,
                            fullness: Double,
                            health: Double = 100,
                            wallet: Int,
                            mutate: (inout GameState) -> Void = { _ in }) throws -> GameEngine {
        var state = try EngineTestSupport.makeState()
        state.wallet = wallet
        state.animals[0].grownSeconds = adult ? 600 : 0
        state.animals[0].fullness = fullness
        state.animals[0].health = health
        mutate(&state)
        return try EngineTestSupport.makeEngine(state: state)
    }
}

private extension Result {
    var failureError: Failure? {
        if case let .failure(error) = self { return error }
        return nil
    }
}
