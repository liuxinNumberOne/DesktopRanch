import XCTest
@testable import GameCore

final class SlotLimitTests: XCTestCase {
    /// 模拟旧存档：栏位 35、动物 35（上限 30 时应自动放归后 5 只并返还金币）
    func testLoadTrimsAnimalsBeyondSlotLimitWithRefund() throws {
        let engine = try EngineTestSupport.makeEngine { state in
            state.unlockedSlots = 35
            var nextID = state.nextEntityID
            while state.animals.count < 35 {
                state.animals.append(AnimalState(id: AnimalID(nextID),
                                                 speciesID: "rabbit",
                                                 quality: .common,
                                                 name: "测试兔\(nextID)",
                                                 fullness: 60))
                nextID += 1
            }
            state.nextEntityID = nextID
        }

        XCTAssertEqual(engine.state.animals.count, 30)
        XCTAssertEqual(engine.state.unlockedSlots, 30)

        let adjustment = try XCTUnwrap(engine.slotLimitAdjustment)
        XCTAssertEqual(adjustment.releasedAnimalIDs.count, 5)
        XCTAssertTrue(engine.state.animals.allSatisfy { !adjustment.releasedAnimalIDs.contains($0.id) })
        // 兔子普通品质 50 金币，放归返还 50% = 25/只
        XCTAssertEqual(adjustment.refundedCoins, 125)
    }

    /// 只有栏位超上限、动物没超时，只夹栏位，不放归
    func testLoadClampsSlotCountWithoutReleasingAnimals() throws {
        let engine = try EngineTestSupport.makeEngine { state in
            state.unlockedSlots = 35
        }

        XCTAssertEqual(engine.state.unlockedSlots, 30)
        XCTAssertEqual(engine.state.animals.count, 1)
        XCTAssertNil(engine.slotLimitAdjustment)
    }

    func testNoAdjustmentWhenAlreadyWithinLimit() throws {
        let engine = try EngineTestSupport.makeEngine()

        XCTAssertNil(engine.slotLimitAdjustment)
        XCTAssertEqual(engine.state.unlockedSlots, 4)
    }
}
