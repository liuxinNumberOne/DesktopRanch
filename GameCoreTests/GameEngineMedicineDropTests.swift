import XCTest
@testable import GameCore

final class GameEngineMedicineDropTests: XCTestCase {
    private let start = EngineTestSupport.now
    private let medicinePrice = 30
    private let medicineHeal = 40

    func testDropMedicineDeductsCoinsAndAssignsToSickAnimal() throws {
        let engine = try EngineTestSupport.makeEngine { state in
            state.wallet = 100
            state.animals[0].health = 30
        }

        let events = try engine.apply(.dropMedicine(itemID: "medicine"), now: start).get()

        XCTAssertEqual(engine.state.wallet, 100 - medicinePrice)
        let item = try XCTUnwrap(engine.state.groundItems.first)
        guard case let .medicine(itemID, assignedTo, takeAt) = item.kind else {
            return XCTFail("期望地面药品，实际 \(item.kind)")
        }
        XCTAssertEqual(itemID, "medicine")
        XCTAssertEqual(assignedTo, engine.state.animals[0].id)
        XCTAssertEqual(takeAt, start.addingTimeInterval(3))
        XCTAssertTrue(events.contains(.groundItemSpawned(item.id)))
        XCTAssertTrue(events.contains(.foodAssigned(item.id, to: engine.state.animals[0].id)))
        XCTAssertTrue(events.contains(.walletChanged))
    }

    func testDropMedicineRejectsWrongKindCapAndFunds() throws {
        let engine = try EngineTestSupport.makeEngine { $0.wallet = 100 }
        XCTAssertEqual(engine.apply(.dropMedicine(itemID: "carrot"), now: start).failureError,
                       .itemNotMedicine("carrot"))

        let fullGround = try EngineTestSupport.makeEngine { state in
            state.wallet = 1_000
            state.nextEntityID = 1_000
            state.groundItems = (0..<12).map { index in
                GroundItem(id: GroundItemID(UInt64(index)),
                           kind: .medicine(itemID: "medicine", assignedTo: nil, takeAt: nil),
                           spawnedAt: EngineTestSupport.now)
            }
        }
        XCTAssertEqual(fullGround.apply(.dropMedicine(itemID: "medicine"), now: start).failureError,
                       .foodGroundFull)
        XCTAssertEqual(fullGround.state.wallet, 1_000)

        let poor = try EngineTestSupport.makeEngine { $0.wallet = 0 }
        XCTAssertEqual(poor.apply(.dropMedicine(itemID: "medicine"), now: start).failureError,
                       .notEnoughCoins(required: medicinePrice, current: 0))
    }

    func testMedicineStaysOnGroundWhenNobodyIsSick() throws {
        let engine = try EngineTestSupport.makeEngine { $0.wallet = 100 }

        let events = try engine.apply(.dropMedicine(itemID: "medicine"), now: start).get()
        let item = try XCTUnwrap(engine.state.groundItems.first)
        guard case let .medicine(_, assignedTo, _) = item.kind else {
            return XCTFail("期望地面药品")
        }
        XCTAssertNil(assignedTo)
        XCTAssertFalse(events.contains(where: { if case .foodAssigned = $0 { return true }; return false }))

        _ = engine.tick(now: start.addingTimeInterval(1))
        guard case let .medicine(_, stillAssigned, _) = engine.state.groundItems[0].kind else {
            return XCTFail("期望地面药品")
        }
        XCTAssertNil(stillAssigned)
    }

    /// 投放时没有生病动物，之后动物病了：tick 应把地面药分配给它（自动认领）。
    func testUnassignedMedicineGetsAssignedOnLaterTick() throws {
        let medicineID = GroundItemID(100)
        let engine = try EngineTestSupport.makeEngine { state in
            state.wallet = 100
            state.nextEntityID = 200
            state.animals[0].health = 30
            state.groundItems = [GroundItem(id: medicineID,
                                            kind: .medicine(itemID: "medicine", assignedTo: nil, takeAt: nil),
                                            spawnedAt: EngineTestSupport.now)]
        }

        let events = engine.tick(now: start.addingTimeInterval(1))

        XCTAssertTrue(events.contains(.foodAssigned(medicineID, to: engine.state.animals[0].id)))
        guard case let .medicine(_, assignedTo, takeAt) = engine.state.groundItems[0].kind else {
            return XCTFail("期望地面药品")
        }
        XCTAssertEqual(assignedTo, engine.state.animals[0].id)
        XCTAssertEqual(takeAt, start.addingTimeInterval(4))
    }

    func testSickAnimalEatsMedicineAfterDelayAndRecovers() throws {
        let engine = try EngineTestSupport.makeEngine { state in
            state.wallet = 100
            state.animals[0].health = 30
        }
        try engine.apply(.dropMedicine(itemID: "medicine"), now: start).get()
        let itemID = try XCTUnwrap(engine.state.groundItems.first?.id)

        let events = engine.tick(now: start.addingTimeInterval(3))

        // 吃药 +40；同一 tick 内自然恢复 +recoverPerMinute × 3s
        let expectedHealth = Double(30 + medicineHeal) + 3 * 1.0 / 60.0
        XCTAssertEqual(engine.state.animals[0].health, expectedHealth, accuracy: 1e-9)
        XCTAssertFalse(engine.state.animals[0].health < engine.config.health.sickBelow, "吃药后应脱离生病状态")
        XCTAssertTrue(engine.state.groundItems.isEmpty)
        XCTAssertTrue(events.contains(.foodEaten(itemID, by: engine.state.animals[0].id)))
        XCTAssertTrue(events.contains(.animalStatusChanged(engine.state.animals[0].id)))
        XCTAssertTrue(events.contains(.groundItemRemoved(itemID)))
    }

    func testClearQuickFoodEmptiesQuickFoodID() throws {
        let engine = try EngineTestSupport.makeEngine { $0.wallet = 100 }
        XCTAssertEqual(engine.state.quickFoodID, "carrot")

        _ = try engine.apply(.clearQuickFood, now: start).get()
        XCTAssertEqual(engine.state.quickFoodID, "")
    }

    /// GroundItem.Kind 新增 medicine case 属于向后兼容扩展：v4 旧档不含该 case 也能解码。
    func testGroundItemMedicineKindRoundTripsThroughSaveJSON() throws {
        let state = try EngineTestSupport.makeEngine { state in
            state.groundItems = [GroundItem(id: GroundItemID(7),
                                            kind: .medicine(itemID: "medicine",
                                                            assignedTo: AnimalID(1),
                                                            takeAt: EngineTestSupport.now),
                                            spawnedAt: EngineTestSupport.now)]
        }.state

        let data = try SaveCodec.encode(state, savedAt: EngineTestSupport.now)
        let decoded = try SaveCodec.decode(data)

        XCTAssertEqual(decoded.state.groundItems.count, 1)
        guard case let .medicine(itemID, assignedTo, takeAt) = decoded.state.groundItems[0].kind else {
            return XCTFail("存档往返后应保持 medicine kind")
        }
        XCTAssertEqual(itemID, "medicine")
        XCTAssertEqual(assignedTo, AnimalID(1))
        XCTAssertEqual(takeAt, EngineTestSupport.now)
    }
}

private extension Result {
    var failureError: Failure? {
        if case let .failure(error) = self { return error }
        return nil
    }
}
