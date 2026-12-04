import XCTest
@testable import GameCore

final class ConfigDecodingTests: XCTestCase {
    func testRealBalanceFileDecodes() throws {
        let config = try GameConfigDecoder.decode(TestBalance.data())

        XCTAssertEqual(config.version, 6)
        XCTAssertEqual(config.start.wallet, 100)
        XCTAssertEqual(config.start.giftAnimalID, "rabbit")
        XCTAssertEqual(config.start.quickFoodID, "carrot")
        XCTAssertEqual(config.slots.initial, 4)
        XCTAssertEqual(config.maxSlots, 30)
        XCTAssertEqual(config.animals.count, 9)
        XCTAssertEqual(config.enabledAnimals.map(\.id), ["rabbit", "cat", "fox", "parrot", "alpaca", "panda", "slime", "whale", "turtle"])

        let rabbit = try XCTUnwrap(config.animal(id: "rabbit"))
        XCTAssertEqual(rabbit.growthSeconds, 600, accuracy: 0.0001)
        XCTAssertEqual(rabbit.coinAmount, 5)
        XCTAssertEqual(rabbit.coinEverySeconds, 30)
        XCTAssertEqual(rabbit.bagPayouts, 10)
        XCTAssertEqual(rabbit.poopIntervalSeconds, 480...720)
        XCTAssertEqual(rabbit.movement, .hop)
        XCTAssertEqual(rabbit.adultPixels, 14)
        XCTAssertEqual(rabbit.babyPixels, 10)
        XCTAssertFalse(rabbit.habits.isEmpty)
        for animal in config.animals {
            XCTAssertFalse(animal.habits.trimmingCharacters(in: .whitespaces).isEmpty,
                           "\(animal.id) 缺少习性文案")
        }

        let panda = try XCTUnwrap(config.animal(id: "panda"))
        XCTAssertEqual(panda.adultPixels, 24)
        XCTAssertEqual(panda.babyPixels, 16)
        XCTAssertEqual(panda.movement, .slow)
        // 大熊猫与乌龟等级互换：熊猫是高档，乌龟是低档
        XCTAssertEqual(panda.price, 40_000)
        XCTAssertEqual(panda.growthSeconds, 720 * 60)
        XCTAssertEqual(panda.coinAmount, 1150)
        XCTAssertEqual(panda.artStyle, .smooth)
        let turtle = try XCTUnwrap(config.animal(id: "turtle"))
        XCTAssertEqual(turtle.price, 888)
        XCTAssertEqual(turtle.growthSeconds, 120 * 60)
        XCTAssertEqual(turtle.coinAmount, 60)
        // 乌龟已换成平滑手绘风素材（2026-11-01）
        XCTAssertEqual(turtle.artStyle, .smooth)

        XCTAssertEqual(config.fullness.decayPerSecond, 100.0 / 7200.0, accuracy: 1e-12)
        XCTAssertEqual(config.coins.petSeconds, 300)
        XCTAssertEqual(config.offline.maxSeconds, 28_800)
        XCTAssertEqual(config.offline.afterSeconds, 60)
        XCTAssertEqual(config.release.refundPercent, 50)

        XCTAssertEqual(config.items.count, 5)
        let carrot = try XCTUnwrap(config.item(id: "carrot"))
        XCTAssertEqual(carrot.kind, .food)
        XCTAssertEqual(carrot.fullness, 8)
        XCTAssertNil(carrot.health)
        let medicine = try XCTUnwrap(config.item(id: "medicine"))
        XCTAssertEqual(medicine.kind, .medicine)
        XCTAssertEqual(medicine.health, 40)

        XCTAssertEqual(config.quality.tiers.count, 5)
        XCTAssertEqual(config.tier(for: .common)?.coinMultiplier, 1.0)
        XCTAssertEqual(config.tier(for: .rainbow)?.coinMultiplier, 3.0)
        XCTAssertEqual(config.quality.priceBase, 2.5)

        XCTAssertEqual(config.decorations.list.count, 3)
        XCTAssertEqual(config.decorations.list.map(\.id), ["flower", "fence", "sign"])
        XCTAssertEqual(config.decorations.refundPercent, 50)

        XCTAssertEqual(config.names.count, 20)
        XCTAssertEqual(config.targets.firstAdultWithinMinutes, 10)
        XCTAssertEqual(config.targets.slotsAtLeastAfter72h, 20)
        XCTAssertEqual(config.targets.slotsFullWithinHours, 240)
    }

    func testUnsupportedVersionIsRejected() throws {
        let text = try TestBalance.text()
        let mutated = replace(text, "version: 6,", with: "version: 7,")
        XCTAssertThrowsError(try GameConfigDecoder.decode(Data(mutated.utf8))) { error in
            XCTAssertEqual(error as? ConfigError, .unsupportedVersion(7))
        }
    }

    func testMissingFieldReportsJsonPath() throws {
        let text = try TestBalance.text()
        let mutated = replace(text, "growthMinutes: 10,", with: "")
        XCTAssertThrowsError(try GameConfigDecoder.decode(Data(mutated.utf8))) { error in
            guard case let ConfigError.malformed(message) = error else {
                return XCTFail("期望 malformed，实际 \(error)")
            }
            XCTAssertTrue(message.contains("animals[0].growthMinutes"), message)
        }
    }

    private func replace(_ text: String, _ target: String, with replacement: String) -> String {
        XCTAssertTrue(text.contains(target), "测试替换目标不存在：\(target)")
        return text.replacingOccurrences(of: target, with: replacement)
    }
}
