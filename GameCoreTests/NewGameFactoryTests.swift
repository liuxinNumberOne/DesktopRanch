import XCTest
@testable import GameCore

final class NewGameFactoryTests: XCTestCase {
    private let fixedNow = Date(timeIntervalSince1970: 1_700_000_000)

    func testStarterStateComesFromConfig() throws {
        let config = try GameConfigDecoder.decode(TestBalance.data())
        let state = try NewGameFactory.make(config: config, now: fixedNow, random: SeededRandom(seed: 42))

        XCTAssertEqual(state.wallet, config.start.wallet)
        XCTAssertEqual(state.unlockedSlots, config.slots.initial)
        XCTAssertEqual(state.quickFoodID, config.start.quickFoodID)
        XCTAssertEqual(state.adultsRaised, 0)
        XCTAssertEqual(state.lifetimeEarned, 0)
        XCTAssertEqual(state.lastTickAt, fixedNow)
        XCTAssertTrue(state.groundItems.isEmpty)
        XCTAssertTrue(state.facilities.isEmpty)
        XCTAssertNil(state.breeding)
        XCTAssertEqual(state.nextEntityID, 2)

        let animal = try XCTUnwrap(state.animals.first)
        XCTAssertEqual(state.animals.count, 1)
        XCTAssertEqual(animal.id, AnimalID(1))
        XCTAssertEqual(animal.speciesID, config.start.giftAnimalID)
        XCTAssertEqual(animal.quality, .common)
        XCTAssertEqual(animal.fullness, config.fullness.initial)
        XCTAssertEqual(animal.health, 100)
        XCTAssertEqual(animal.storedCoins, 0)
        XCTAssertEqual(animal.grownSeconds, 0)
        XCTAssertTrue(config.names.contains(animal.name))

        let rabbit = try XCTUnwrap(config.animal(id: animal.speciesID))
        XCTAssertTrue(rabbit.poopIntervalSeconds.contains(animal.poopCountdown))
    }

    func testSameSeedProducesSameNewGame() throws {
        let config = try GameConfigDecoder.decode(TestBalance.data())
        let first = try NewGameFactory.make(config: config, now: fixedNow, random: SeededRandom(seed: 7))
        let second = try NewGameFactory.make(config: config, now: fixedNow, random: SeededRandom(seed: 7))
        XCTAssertEqual(first, second)
    }
}
