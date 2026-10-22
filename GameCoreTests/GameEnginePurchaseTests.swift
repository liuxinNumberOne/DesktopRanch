import XCTest
@testable import GameCore

final class GameEnginePurchaseTests: XCTestCase {
    func testBuyAnimalDeductsPriceAndAddsAnimal() throws {
        let engine = try EngineTestSupport.makeEngine { $0.wallet = 1_000 }

        let events = try engine.apply(.buyAnimal(speciesID: "cat", quality: .good), now: EngineTestSupport.now).get()

        XCTAssertEqual(engine.state.wallet, 625)
        XCTAssertEqual(engine.state.animals.count, 2)
        XCTAssertEqual(engine.state.nextEntityID, 3)

        let bought = try XCTUnwrap(engine.state.animals.last)
        XCTAssertEqual(bought.speciesID, "cat")
        XCTAssertEqual(bought.quality, .good)
        XCTAssertEqual(bought.fullness, 60)
        XCTAssertEqual(bought.health, 100)
        XCTAssertEqual(bought.storedCoins, 0)
        XCTAssertTrue(engine.config.names.contains(bought.name))
        XCTAssertTrue(events.contains(.walletChanged))
        XCTAssertTrue(events.contains(.animalAdded(bought.id)))
    }

    func testBuyAnimalRequiresEnoughCoins() throws {
        let engine = try EngineTestSupport.makeEngine { $0.wallet = 100 }

        try engine.apply(.buyAnimal(speciesID: "rabbit", quality: .common), now: EngineTestSupport.now).get()
        XCTAssertEqual(engine.state.wallet, 50)

        let result = engine.apply(.buyAnimal(speciesID: "cat", quality: .common), now: EngineTestSupport.now)
        XCTAssertEqual(result.failureError, .notEnoughCoins(required: 150, current: 50))
    }

    func testBuyAnimalRequiresEmptySlot() throws {
        let engine = try EngineTestSupport.makeEngine {
            $0.wallet = 1_000
            $0.unlockedSlots = 1
        }

        let result = engine.apply(.buyAnimal(speciesID: "rabbit", quality: .common), now: EngineTestSupport.now)
        XCTAssertEqual(result.failureError, .slotsFull)
    }

    func testBuyAnimalRejectsUnpurchasableQualityAndUnknownSpecies() throws {
        let engine = try EngineTestSupport.makeEngine { $0.wallet = 10_000 }

        XCTAssertEqual(engine.apply(.buyAnimal(speciesID: "rabbit", quality: .rare), now: EngineTestSupport.now).failureError,
                       .qualityNotPurchasable(.rare))
        XCTAssertEqual(engine.apply(.buyAnimal(speciesID: "dragon", quality: .common), now: EngineTestSupport.now).failureError,
                       .unknownSpecies("dragon"))
        // 未启用的品种（完整版才开放）不可购买
        XCTAssertEqual(engine.apply(.buyAnimal(speciesID: "slime", quality: .common), now: EngineTestSupport.now).failureError,
                       .unknownSpecies("slime"))
    }

    func testBuySlotIncreasesSlotsAndChargesNextPrice() throws {
        let engine = try EngineTestSupport.makeEngine { $0.wallet = 1_000 }

        XCTAssertEqual(engine.nextSlotPrice, 100)
        try engine.apply(.buySlot, now: EngineTestSupport.now).get()
        XCTAssertEqual(engine.state.unlockedSlots, 5)
        XCTAssertEqual(engine.state.wallet, 900)
        XCTAssertEqual(engine.nextSlotPrice, 300)

        try engine.apply(.buySlot, now: EngineTestSupport.now).get()
        XCTAssertEqual(engine.state.unlockedSlots, 6)
        XCTAssertEqual(engine.state.wallet, 600)
    }

    func testBuySlotRequiresCoinsAndRespectsMaxSlots() throws {
        let poor = try EngineTestSupport.makeEngine { $0.wallet = 0 }
        XCTAssertEqual(poor.apply(.buySlot, now: EngineTestSupport.now).failureError,
                       .notEnoughCoins(required: 100, current: 0))

        let maxed = try EngineTestSupport.makeEngine {
            $0.wallet = 1_000_000
            $0.unlockedSlots = 12
        }
        XCTAssertNil(maxed.nextSlotPrice)
        XCTAssertEqual(maxed.apply(.buySlot, now: EngineTestSupport.now).failureError, .maxSlotsReached)
    }

    func testReleaseRefundsHalfPricePlusBag() throws {
        var state = try EngineTestSupport.makeState()
        state.wallet = 1_000
        state.animals[0].storedCoins = 7
        let engine = try EngineTestSupport.makeEngine(state: state)
        let starter = try XCTUnwrap(engine.state.animals.first)

        let events = try engine.apply(.release(starter.id), now: EngineTestSupport.now).get()

        XCTAssertTrue(engine.state.animals.isEmpty)
        XCTAssertEqual(engine.state.wallet, 1_032)
        XCTAssertTrue(events.contains(.walletChanged))
        XCTAssertTrue(events.contains(.animalRemoved(starter.id)))
    }

    func testReleaseUnknownAnimalFails() throws {
        let engine = try EngineTestSupport.makeEngine()
        let result = engine.apply(.release(AnimalID(999)), now: EngineTestSupport.now)
        XCTAssertEqual(result.failureError, .unknownAnimal(AnimalID(999)))
    }

    func testSetQuickFoodValidatesKindUnlockAndExistence() throws {
        let engine = try EngineTestSupport.makeEngine { $0.wallet = 1_000 }

        try engine.apply(.setQuickFood(itemID: "carrot"), now: EngineTestSupport.now).get()
        XCTAssertEqual(engine.state.quickFoodID, "carrot")

        XCTAssertEqual(engine.apply(.setQuickFood(itemID: "alfalfa"), now: EngineTestSupport.now).failureError,
                       .itemNotUnlocked("alfalfa"))
        XCTAssertEqual(engine.apply(.setQuickFood(itemID: "medicine"), now: EngineTestSupport.now).failureError,
                       .itemNotFood("medicine"))
        XCTAssertEqual(engine.apply(.setQuickFood(itemID: "nope"), now: EngineTestSupport.now).failureError,
                       .unknownItem("nope"))

        var unlocked = try EngineTestSupport.makeState()
        unlocked.adultsRaised = 1
        let unlockedEngine = try EngineTestSupport.makeEngine(state: unlocked)
        try unlockedEngine.apply(.setQuickFood(itemID: "alfalfa"), now: EngineTestSupport.now).get()
        XCTAssertEqual(unlockedEngine.state.quickFoodID, "alfalfa")
    }
}

private extension Result {
    var failureError: Failure? {
        if case let .failure(error) = self { return error }
        return nil
    }
}
