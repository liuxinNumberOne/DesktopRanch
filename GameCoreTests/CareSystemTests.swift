import XCTest
@testable import GameCore

final class CareSystemTests: XCTestCase {
    private let start = EngineTestSupport.now

    // MARK: - 产便

    func testPoopSpawnsWhenCountdownReachesZero() throws {
        let engine = try makeEngine { state in
            state.animals[0].poopCountdown = 1
        }
        let animalID = engine.state.animals[0].id

        let events = engine.tick(now: start.addingTimeInterval(1))

        let poops = engine.state.groundItems.filter {
            if case .poop = $0.kind { return true }
            return false
        }
        XCTAssertEqual(poops.count, 1)
        guard case let .poop(owner) = try XCTUnwrap(poops.first).kind else {
            return XCTFail("期望便便")
        }
        XCTAssertEqual(owner, animalID)
        XCTAssertTrue(events.contains(.groundItemSpawned(try XCTUnwrap(poops.first).id)))
        XCTAssertTrue(engine.state.animals[0].poopCountdown > 0)
    }

    func testPoopStopsAtPerAnimalCapAndDoesNotRefillImmediately() throws {
        let engine = try makeEngine { state in
            state.animals[0].poopCountdown = 1
            state.nextEntityID = 100
            state.groundItems = (0..<5).map { index in
                GroundItem(id: GroundItemID(UInt64(index)),
                           kind: .poop(owner: state.animals[0].id),
                           spawnedAt: EngineTestSupport.now)
            }
        }
        XCTAssertEqual(engine.poopCount(for: engine.state.animals[0].id), 5)

        _ = engine.tick(now: start.addingTimeInterval(1))
        XCTAssertEqual(engine.poopCount(for: engine.state.animals[0].id), 5)

        // 清理一坨后不应立刻补一坨（否则永远清不干净）
        let firstPoop = try XCTUnwrap(engine.state.groundItems.first)
        try engine.apply(.pickUp(firstPoop.id), now: start.addingTimeInterval(2)).get()
        XCTAssertEqual(engine.poopCount(for: engine.state.animals[0].id), 4)

        _ = engine.tick(now: start.addingTimeInterval(3))
        XCTAssertEqual(engine.poopCount(for: engine.state.animals[0].id), 4)
    }

    func testPoopCountdownIsNotAdvancedOffline() throws {
        let engine = try makeEngine { state in
            state.animals[0].poopCountdown = 100
        }

        _ = engine.settleOffline(now: start.addingTimeInterval(3600))

        XCTAssertEqual(engine.state.animals[0].poopCountdown, 100, accuracy: 0.0001)
        XCTAssertEqual(engine.poopCount(for: engine.state.animals[0].id), 0)
    }

    // MARK: - 健康

    func testHealthDropsWithFourPoops() throws {
        let engine = try makeEngine { state in
            state.animals[0].poopCountdown = 10_000
            state.groundItems = (0..<4).map { index in
                GroundItem(id: GroundItemID(UInt64(index)),
                           kind: .poop(owner: state.animals[0].id),
                           spawnedAt: EngineTestSupport.now)
            }
        }

        _ = engine.tick(now: start.addingTimeInterval(60))

        // 达标后净扣 poopPenaltyPerMinute(2) - recover(1) = 1/分钟
        XCTAssertEqual(engine.state.animals[0].health, 99, accuracy: 1e-9)
    }

    // 3 坨未达 poopPenaltyAtLeast(4) 门槛：不扣健康，保持满值
    func testHealthKeepsWithThreePoops() throws {
        let engine = try makeEngine { state in
            state.animals[0].poopCountdown = 10_000
            state.groundItems = (0..<3).map { index in
                GroundItem(id: GroundItemID(UInt64(index)),
                           kind: .poop(owner: state.animals[0].id),
                           spawnedAt: EngineTestSupport.now)
            }
        }

        _ = engine.tick(now: start.addingTimeInterval(60))

        XCTAssertEqual(engine.state.animals[0].health, 100, accuracy: 1e-9)
    }

    func testHealthDropsWhenStarving() throws {
        let engine = try makeEngine { state in
            state.animals[0].poopCountdown = 10_000
            state.animals[0].fullness = 0
        }

        _ = engine.tick(now: start.addingTimeInterval(60))

        XCTAssertEqual(engine.state.animals[0].health, 97, accuracy: 1e-9)
    }

    func testPoopAndStarvationPenaltiesStack() throws {
        let engine = try makeEngine { state in
            state.animals[0].poopCountdown = 10_000
            state.animals[0].fullness = 0
            state.groundItems = (0..<4).map { index in
                GroundItem(id: GroundItemID(UInt64(index)),
                           kind: .poop(owner: state.animals[0].id),
                           spawnedAt: EngineTestSupport.now)
            }
        }

        _ = engine.tick(now: start.addingTimeInterval(60))

        // 便便(2) + 饿(3) - 回复(1) = 4/分钟
        XCTAssertEqual(engine.state.animals[0].health, 96, accuracy: 1e-9)
    }

    func testHealthRecoversWhenCaredFor() throws {
        let engine = try makeEngine { state in
            state.animals[0].poopCountdown = 10_000
            state.animals[0].fullness = 100
            state.animals[0].health = 50
        }

        _ = engine.tick(now: start.addingTimeInterval(60))

        XCTAssertEqual(engine.state.animals[0].health, 51, accuracy: 1e-9)
    }

    func testHealthClampsBetweenZeroAndHundred() throws {
        let engine = try makeEngine { state in
            state.animals[0].poopCountdown = 100_000
            state.animals[0].fullness = 0
            state.animals[0].health = 1
            state.groundItems = (0..<3).map { index in
                GroundItem(id: GroundItemID(UInt64(index)),
                           kind: .poop(owner: state.animals[0].id),
                           spawnedAt: EngineTestSupport.now)
            }
        }

        _ = engine.tick(now: start.addingTimeInterval(600))
        XCTAssertEqual(engine.state.animals[0].health, 0, accuracy: 1e-9)

        let healthy = try makeEngine { state in
            state.animals[0].poopCountdown = 10_000
            state.animals[0].health = 100
        }
        _ = healthy.tick(now: start.addingTimeInterval(600))
        XCTAssertEqual(healthy.state.animals[0].health, 100, accuracy: 1e-9)
    }

    func testSicknessSlowsProductionAndStopsItWhenSevere() throws {
        let sick = try makeEngine { state in
            state.animals[0].poopCountdown = 10_000
            state.animals[0].grownSeconds = 600
            state.animals[0].fullness = 100
            state.animals[0].health = 49
        }
        XCTAssertTrue(sick.isSick(sick.state.animals[0]))
        _ = sick.tick(now: start.addingTimeInterval(30))
        XCTAssertEqual(sick.state.animals[0].storedCoins, 2)

        let stopped = try makeEngine { state in
            state.animals[0].poopCountdown = 10_000
            state.animals[0].grownSeconds = 600
            state.animals[0].fullness = 100
            state.animals[0].health = 19
        }
        XCTAssertFalse(stopped.isProducing(stopped.state.animals[0]))
        _ = stopped.tick(now: start.addingTimeInterval(30))
        XCTAssertEqual(stopped.state.animals[0].storedCoins, 0)
    }

    // MARK: - 药品与清理

    func testMedicineHealsAndCostsCoins() throws {
        let engine = try makeEngine { state in
            state.wallet = 100
            state.animals[0].health = 30
        }
        let animalID = engine.state.animals[0].id

        let events = try engine.apply(.useMedicine(animalID: animalID, itemID: "medicine"),
                                      now: start).get()

        XCTAssertEqual(engine.state.wallet, 70)
        XCTAssertEqual(engine.state.animals[0].health, 70)
        XCTAssertTrue(events.contains(.walletChanged))
        XCTAssertTrue(events.contains(.animalStatusChanged(animalID)))
    }

    /// 重病（健康 < 10）一剂补到 45 仍算生病，需第二剂
    func testSevereSicknessNeedsTwoDoses() throws {
        let engine = try makeEngine { state in
            state.wallet = 100
            state.animals[0].health = 5
        }
        let animalID = engine.state.animals[0].id

        try engine.apply(.useMedicine(animalID: animalID, itemID: "medicine"), now: start).get()
        XCTAssertEqual(engine.state.animals[0].health, 45, accuracy: 1e-9)
        XCTAssertTrue(engine.isSick(engine.state.animals[0]))

        try engine.apply(.useMedicine(animalID: animalID, itemID: "medicine"), now: start).get()
        XCTAssertEqual(engine.state.animals[0].health, 85, accuracy: 1e-9)
        XCTAssertFalse(engine.isSick(engine.state.animals[0]))
    }

    func testMedicineRejectsWrongItemPoorWalletAndUnknownAnimal() throws {
        let engine = try makeEngine { state in
            state.wallet = 10
        }
        let animalID = engine.state.animals[0].id

        XCTAssertEqual(engine.apply(.useMedicine(animalID: animalID, itemID: "carrot"), now: start).failureError,
                       .itemNotMedicine("carrot"))
        XCTAssertEqual(engine.apply(.useMedicine(animalID: animalID, itemID: "nope"), now: start).failureError,
                       .unknownItem("nope"))
        XCTAssertEqual(engine.apply(.useMedicine(animalID: AnimalID(99), itemID: "medicine"), now: start).failureError,
                       .unknownAnimal(AnimalID(99)))
        XCTAssertEqual(engine.apply(.useMedicine(animalID: animalID, itemID: "medicine"), now: start).failureError,
                       .notEnoughCoins(required: 30, current: 10))
    }

    func testTreatAllSickHealsEverySickAnimal() throws {
        let engine = try makeEngine { state in
            state.wallet = 200
            state.unlockedSlots = 4
            state.animals[0].health = 5
            var second = state.animals[0]
            second = AnimalState(id: AnimalID(state.nextEntityID),
                                 speciesID: second.speciesID,
                                 quality: second.quality,
                                 name: "第二只",
                                 fullness: second.fullness,
                                 health: 40)
            state.nextEntityID += 1
            state.animals.append(second)
        }
        let first = engine.state.animals[0].id
        let second = engine.state.animals[1].id

        let events = try engine.apply(.treatAllSick(itemID: "medicine"), now: start).get()

        XCTAssertEqual(engine.state.animals[0].health, 85, accuracy: 1e-9)
        XCTAssertEqual(engine.state.animals[1].health, 80, accuracy: 1e-9)
        XCTAssertFalse(engine.isSick(engine.state.animals[0]))
        XCTAssertFalse(engine.isSick(engine.state.animals[1]))
        XCTAssertEqual(engine.state.wallet, 110)
        XCTAssertTrue(events.contains(.animalStatusChanged(first)))
        XCTAssertTrue(events.contains(.animalStatusChanged(second)))
    }

    func testTreatAllSickStopsWhenWalletRunsOut() throws {
        let engine = try makeEngine { state in
            state.wallet = 30
            state.animals[0].health = 5
        }

        try engine.apply(.treatAllSick(itemID: "medicine"), now: start).get()

        XCTAssertEqual(engine.state.wallet, 0)
        XCTAssertEqual(engine.state.animals[0].health, 45, accuracy: 1e-9)
        XCTAssertTrue(engine.isSick(engine.state.animals[0]))
    }

    func testTreatAllSickFailsWhenNobodyIsSickOrBroke() throws {
        let healthy = try makeEngine { $0.wallet = 100 }
        XCTAssertEqual(healthy.apply(.treatAllSick(itemID: "medicine"), now: start).failureError,
                       .noSickAnimals)

        let broke = try makeEngine { state in
            state.wallet = 10
            state.animals[0].health = 10
        }
        XCTAssertEqual(broke.apply(.treatAllSick(itemID: "medicine"), now: start).failureError,
                       .notEnoughCoins(required: 30, current: 10))
    }

    func testCleaningPoopRewardsCoins() throws {
        let poopID = GroundItemID(50)
        let engine = try makeEngine { state in
            state.wallet = 100
            state.animals[0].poopCountdown = 10_000
            state.groundItems = [GroundItem(id: poopID,
                                            kind: .poop(owner: state.animals[0].id),
                                            spawnedAt: EngineTestSupport.now)]
        }

        let events = try engine.apply(.pickUp(poopID), now: start).get()

        XCTAssertEqual(engine.state.wallet, 101)
        XCTAssertEqual(engine.state.lifetimeEarned, 1)
        XCTAssertTrue(engine.state.groundItems.isEmpty)
        XCTAssertTrue(events.contains(.walletChanged))
        XCTAssertTrue(events.contains(.groundItemRemoved(poopID)))
    }

    // MARK: - Helpers

    private func makeEngine(mutate: (inout GameState) -> Void) throws -> GameEngine {
        var state = try EngineTestSupport.makeState()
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
