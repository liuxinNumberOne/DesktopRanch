import XCTest
@testable import GameCore

final class ConfigValidatorTests: XCTestCase {
    func testZeroGrowthIsRejected() throws {
        try assertInvalid(replace("growthMinutes: 10,", with: "growthMinutes: 0,"),
                          path: "animals[0].growthMinutes")
    }

    func testDuplicateAnimalIDIsRejected() throws {
        try assertInvalid(replace("id: \"cat\",", with: "id: \"rabbit\","),
                          path: "animals[1].id")
    }

    func testUnknownGiftAnimalIsRejected() throws {
        try assertInvalid(replace("giftAnimal: \"rabbit\",", with: "giftAnimal: \"dragon\","),
                          path: "start.giftAnimal")
    }

    func testQuickFoodMustBeFood() throws {
        try assertInvalid(replace("quickFood: \"carrot\",", with: "quickFood: \"medicine\","),
                          path: "start.quickFood")
    }

    func testUnknownMovementIsRejected() throws {
        try assertInvalid(replace("movement: \"hop\",", with: "movement: \"teleport\","),
                          path: "animals[0].movement")
    }

    func testQualityMustContainAllFiveTiers() throws {
        try assertInvalid(replace(#"{ id: "rainbow", name: "彩色", stars: 5, coinMultiplier: 3.0, purchasable: true },"#, with: ""),
                          path: "quality.tiers")
    }

    func testNegativeSlotPriceIsRejected() throws {
        try assertInvalid(replace("100, 300, 800, 2000, 5000, 12000, 30000, 75000,",
                                  with: "-1, 300, 800, 2000, 5000, 12000, 30000, 75000,"),
                          path: "slots.prices[0]")
    }

    private func replace(_ target: String, with replacement: String) throws -> Data {
        let text = try TestBalance.text()
        XCTAssertTrue(text.contains(target), "测试替换目标不存在：\(target)")
        return Data(text.replacingOccurrences(of: target, with: replacement).utf8)
    }

    private func assertInvalid(_ data: Data,
                               path: String,
                               file: StaticString = #filePath,
                               line: UInt = #line) {
        XCTAssertThrowsError(try GameConfigDecoder.decode(data), file: file, line: line) { error in
            guard case let ConfigError.invalid(actualPath, _) = error else {
                return XCTFail("期望 invalid，实际 \(error)", file: file, line: line)
            }
            XCTAssertEqual(actualPath, path, file: file, line: line)
        }
    }
}
