import XCTest
@testable import GameCore

final class SeededRandomTests: XCTestCase {
    func testSameSeedProducesSameSequence() {
        let a = SeededRandom(seed: 42)
        let b = SeededRandom(seed: 42)
        let sequenceA = (0..<16).map { _ in a.nextUInt64() }
        let sequenceB = (0..<16).map { _ in b.nextUInt64() }
        XCTAssertEqual(sequenceA, sequenceB)
    }

    func testDifferentSeedsDiverge() {
        let a = SeededRandom(seed: 1)
        let b = SeededRandom(seed: 2)
        XCTAssertNotEqual(a.nextUInt64(), b.nextUInt64())
    }

    /// 基准值锁定算法，防止无意改动随机序列破坏已有存档/测试的可复现性。
    func testGoldenSequence() {
        let random = SeededRandom(seed: 42)
        XCTAssertEqual((0..<4).map { _ in random.nextUInt64() }, [
            13_679_457_532_755_275_413,
            2_949_826_092_126_892_291,
            5_139_283_748_462_763_858,
            6_349_198_060_258_255_764,
        ])
    }

    func testNextDoubleStaysInUnitInterval() {
        let random = SeededRandom(seed: 7)
        for _ in 0..<1_000 {
            let value = random.nextDouble()
            XCTAssertGreaterThanOrEqual(value, 0)
            XCTAssertLessThan(value, 1)
        }
    }

    func testNextIntStaysInRangeAndCoversEveryValue() {
        let random = SeededRandom(seed: 99)
        var seen = Set<Int>()
        for _ in 0..<1_000 {
            let value = random.nextInt(in: 3..<8)
            XCTAssertGreaterThanOrEqual(value, 3)
            XCTAssertLessThan(value, 8)
            seen.insert(value)
        }
        XCTAssertEqual(seen, Set(3..<8))
    }

    func testChanceIsClampedToZeroAndHundred() {
        let random = SeededRandom(seed: 5)
        for _ in 0..<100 {
            XCTAssertFalse(random.chance(percent: -10))
            XCTAssertTrue(random.chance(percent: 100))
            XCTAssertTrue(random.chance(percent: 250))
        }
    }
}
