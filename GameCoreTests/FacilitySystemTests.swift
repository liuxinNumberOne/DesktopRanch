import XCTest
@testable import GameCore

final class FacilitySystemTests: XCTestCase {
    private let start = EngineTestSupport.now

    // MARK: - 购买与升级

    func testPurchaseFacilityDeductsPriceAndStartsTimer() throws {
        let engine = try makeEngine(wallet: 1_000)

        let events = try engine.apply(.buyFacility(facilityID: "beehive"), now: start).get()

        XCTAssertEqual(engine.state.wallet, 200)
        XCTAssertEqual(engine.facilityLevel("beehive"), 1)
        XCTAssertEqual(engine.state.facilities["beehive"]?.nextActionAt, start.addingTimeInterval(60))
        XCTAssertTrue(events.contains(.walletChanged))
        XCTAssertTrue(events.contains(.facilityChanged("beehive")))
    }

    func testCannotBuySameFacilityTwice() throws {
        let engine = try makeEngine(wallet: 5_000)
        try engine.apply(.buyFacility(facilityID: "beehive"), now: start).get()

        XCTAssertEqual(engine.apply(.buyFacility(facilityID: "beehive"), now: start).failureError,
                       .facilityAlreadyOwned("beehive"))
    }

    func testPurchaseRejectsUnknownFacilityAndPoorWallet() throws {
        let engine = try makeEngine(wallet: 10)

        XCTAssertEqual(engine.apply(.buyFacility(facilityID: "castle"), now: start).failureError,
                       .unknownFacility("castle"))
        XCTAssertEqual(engine.apply(.buyFacility(facilityID: "beehive"), now: start).failureError,
                       .notEnoughCoins(required: 800, current: 10))
    }

    func testUpgradePriceDoublesEachLevelAndStopsAtMax() throws {
        let engine = try makeEngine(wallet: 100_000)
        try engine.apply(.buyFacility(facilityID: "beehive"), now: start).get()

        XCTAssertEqual(engine.facilityUpgradePrice("beehive"), 1_600)
        try engine.apply(.upgradeFacility(facilityID: "beehive"), now: start).get()
        XCTAssertEqual(engine.facilityLevel("beehive"), 2)
        XCTAssertEqual(engine.facilityUpgradePrice("beehive"), 3_200)
        // Lv2 间隔从 60s 变 50s
        XCTAssertEqual(engine.state.facilities["beehive"]?.nextActionAt, start.addingTimeInterval(50))

        try engine.apply(.upgradeFacility(facilityID: "beehive"), now: start).get() // Lv3
        try engine.apply(.upgradeFacility(facilityID: "beehive"), now: start).get() // Lv4
        try engine.apply(.upgradeFacility(facilityID: "beehive"), now: start).get() // Lv5
        XCTAssertEqual(engine.facilityLevel("beehive"), 5)
        XCTAssertNil(engine.facilityUpgradePrice("beehive"))
        XCTAssertEqual(engine.apply(.upgradeFacility(facilityID: "beehive"), now: start).failureError,
                       .facilityMaxLevel("beehive"))
    }

    func testUpgradeRequiresOwnership() throws {
        let engine = try makeEngine(wallet: 100_000)
        XCTAssertEqual(engine.apply(.upgradeFacility(facilityID: "broom"), now: start).failureError,
                       .facilityNotOwned("broom"))
    }

    // MARK: - 蜂巢

    func testBeehiveCollectsFullBagsOnly() throws {
        var state = try EngineTestSupport.makeState()
        state.wallet = 0
        state.animals[0].grownSeconds = 600
        state.animals[0].fullness = 100
        state.animals[0].storedCoins = 50   // 兔子容量 = 5 × 10 = 50，正好满
        let second = AnimalState(id: AnimalID(2),
                                 speciesID: "rabbit", quality: .common, name: "二号",
                                 grownSeconds: 600, fullness: 100, storedCoins: 10)
        state.animals.append(second)
        state.nextEntityID = 3
        state.facilities["beehive"] = FacilityState(level: 1, nextActionAt: start)

        let engine = try EngineTestSupport.makeEngine(state: state)
        let events = engine.tick(now: start.addingTimeInterval(1))

        XCTAssertEqual(engine.state.wallet, 50)
        XCTAssertEqual(engine.state.animals[0].storedCoins, 0)
        XCTAssertEqual(engine.state.animals[1].storedCoins, 10, "未满的钱袋不自动收取")
        XCTAssertTrue(events.contains(.walletChanged))
    }

    func testBeehiveBeeCountFollowsLevel() throws {
        let config = try EngineTestSupport.config()
        let beehive = try XCTUnwrap(config.facility(id: "beehive"))

        XCTAssertEqual([1, 2, 3, 4, 5].map { beehive.beeCount(level: $0) }, [1, 3, 6, 10, 15])
        // 越界取边界值
        XCTAssertEqual(beehive.beeCount(level: 0), 1)
        XCTAssertEqual(beehive.beeCount(level: 99), 15)
    }

    func testBeehiveIntervalShortensWithLevel() throws {
        let config = try EngineTestSupport.config()
        let beehive = try XCTUnwrap(config.facility(id: "beehive"))

        XCTAssertEqual([1, 2, 3, 4, 5].map { FacilitySystem.interval(beehive, level: $0) },
                       [60, 50, 40, 30, 10],
                       "满级每 10 秒派出一轮蜜蜂")
    }

    /// 蜜蜂数就是单次收取上限：Lv1 只有 1 只蜜蜂，一轮只收走 1 只满袋动物
    func testBeehiveCollectsFullBagsUpToBeeCount() throws {
        var state = try EngineTestSupport.makeState()
        state.wallet = 0
        state.animals[0].grownSeconds = 600
        state.animals[0].fullness = 100
        state.animals[0].storedCoins = 50
        for index in 1...2 {
            state.animals.append(AnimalState(id: AnimalID(UInt64(index + 1)),
                                             speciesID: "rabbit", quality: .common, name: "备用\(index)",
                                             grownSeconds: 600, fullness: 100, storedCoins: 50))
        }
        state.nextEntityID = 4
        state.facilities["beehive"] = FacilityState(level: 1, nextActionAt: start)

        let engine = try EngineTestSupport.makeEngine(state: state)
        _ = engine.tick(now: start.addingTimeInterval(1))

        XCTAssertEqual(engine.state.wallet, 50)
        XCTAssertEqual(engine.state.animals[1].storedCoins, 50, "没有蜜蜂可派，多出的满袋动物留到下一轮")
    }

    /// Lv2 有 3 只蜜蜂 → 3 只满袋动物一次收完，第 4 只等下一轮
    func testHigherLevelBeehiveCollectsMoreFullBags() throws {
        var state = try EngineTestSupport.makeState()
        state.wallet = 0
        state.animals[0].grownSeconds = 600
        state.animals[0].fullness = 100
        state.animals[0].storedCoins = 50
        for index in 1...3 {
            state.animals.append(AnimalState(id: AnimalID(UInt64(index + 1)),
                                             speciesID: "rabbit", quality: .common, name: "备用\(index)",
                                             grownSeconds: 600, fullness: 100, storedCoins: 50))
        }
        state.nextEntityID = 5
        state.facilities["beehive"] = FacilityState(level: 2, nextActionAt: start)

        let engine = try EngineTestSupport.makeEngine(state: state)
        _ = engine.tick(now: start.addingTimeInterval(1))

        XCTAssertEqual(engine.state.wallet, 150)
        XCTAssertEqual(engine.state.animals[0].storedCoins, 0)
        XCTAssertEqual(engine.state.animals[3].storedCoins, 50, "超出蜜蜂数的满袋动物不收")
    }

    func testBeesCollectGroundCoinsUpToBeeCount() throws {
        var state = try EngineTestSupport.makeState()
        state.wallet = 0
        state.animals[0].poopCountdown = 10_000
        state.animals[0].storedCoins = 0
        state.groundItems = (0..<5).map { index in
            GroundItem(id: GroundItemID(UInt64(index)), kind: .coin(value: 7), spawnedAt: start)
        }
        state.facilities["beehive"] = FacilityState(level: 1, nextActionAt: start)
        let engine = try EngineTestSupport.makeEngine(state: state)

        let events = engine.tick(now: start.addingTimeInterval(1))

        // Lv1 放 1 只蜜蜂 → 只捡 1 枚
        XCTAssertEqual(engine.state.wallet, 7)
        XCTAssertEqual(engine.state.groundItems.count, 4)
        XCTAssertEqual(engine.state.lifetimeEarned, 7)
        XCTAssertTrue(events.contains(.walletChanged))
        XCTAssertTrue(events.contains(.groundItemRemoved(GroundItemID(0))))
    }

    func testHigherLevelBeehiveCollectsMoreCoins() throws {
        var state = try EngineTestSupport.makeState()
        state.wallet = 0
        state.animals[0].poopCountdown = 10_000
        state.groundItems = (0..<8).map { index in
            GroundItem(id: GroundItemID(UInt64(index)), kind: .coin(value: 2), spawnedAt: start)
        }
        state.facilities["beehive"] = FacilityState(level: 2, nextActionAt: start)
        let engine = try EngineTestSupport.makeEngine(state: state)

        _ = engine.tick(now: start.addingTimeInterval(1))

        // Lv2 放 3 只蜜蜂 → 捡 3 枚
        XCTAssertEqual(engine.state.wallet, 6)
        XCTAssertEqual(engine.state.groundItems.count, 5)
    }

    func testBeesDoNothingWithoutGroundCoins() throws {
        var state = try EngineTestSupport.makeState()
        state.wallet = 0
        state.animals[0].poopCountdown = 10_000
        state.animals[0].storedCoins = 0
        state.facilities["beehive"] = FacilityState(level: 5, nextActionAt: start)
        let engine = try EngineTestSupport.makeEngine(state: state)

        let events = engine.tick(now: start.addingTimeInterval(1))

        XCTAssertEqual(engine.state.wallet, 0)
        XCTAssertFalse(events.contains(where: { if case .groundItemRemoved = $0 { return true }; return false }))
    }

    // MARK: - 扫帚

    func testBroomClearsOnePoopAndGivesReward() throws {
        var state = try EngineTestSupport.makeState()
        state.wallet = 0
        state.animals[0].poopCountdown = 10_000
        state.groundItems = (0..<2).map { index in
            GroundItem(id: GroundItemID(UInt64(index)),
                       kind: .poop(owner: state.animals[0].id),
                       spawnedAt: EngineTestSupport.now)
        }
        state.facilities["broom"] = FacilityState(level: 1, nextActionAt: start)
        let engine = try EngineTestSupport.makeEngine(state: state)

        let events = engine.tick(now: start.addingTimeInterval(1))

        XCTAssertEqual(engine.state.groundItems.count, 1, "一次只清一坨")
        XCTAssertEqual(engine.state.wallet, 1, "清理奖励 +1")
        XCTAssertTrue(events.contains(.groundItemRemoved(GroundItemID(0))))
    }

    func testBroomDoesNothingWithoutPoop() throws {
        var state = try EngineTestSupport.makeState()
        state.animals[0].poopCountdown = 10_000
        state.facilities["broom"] = FacilityState(level: 1, nextActionAt: start)
        let engine = try EngineTestSupport.makeEngine(state: state)

        let events = engine.tick(now: start.addingTimeInterval(1))

        XCTAssertFalse(events.contains(where: { if case .groundItemRemoved = $0 { return true }; return false }))
    }

    // MARK: - 布谷屋

    func testCuckooFeedsHungryAnimalAndChargesFood() throws {
        var state = try EngineTestSupport.makeState()
        state.wallet = 100
        state.animals[0].fullness = 30
        state.animals[0].poopCountdown = 10_000
        state.facilities["cuckoo"] = FacilityState(level: 1, nextActionAt: start)
        let engine = try EngineTestSupport.makeEngine(state: state)

        let events = engine.tick(now: start.addingTimeInterval(1))

        XCTAssertEqual(engine.state.wallet, 95, "Lv1 用最便宜食物（胡萝卜 5）")
        let food = try XCTUnwrap(engine.state.groundItems.first)
        guard case let .food(itemID, assignedTo, _) = food.kind else {
            return XCTFail("期望食物，实际 \(food.kind)")
        }
        XCTAssertEqual(itemID, "carrot")
        XCTAssertEqual(assignedTo, engine.state.animals[0].id)
        XCTAssertTrue(events.contains(.groundItemSpawned(food.id)))
    }

    func testCuckooDoesNothingWhenNobodyIsHungry() throws {
        var state = try EngineTestSupport.makeState()
        state.wallet = 100
        state.animals[0].fullness = 90
        state.animals[0].poopCountdown = 10_000
        state.facilities["cuckoo"] = FacilityState(level: 1, nextActionAt: start)
        let engine = try EngineTestSupport.makeEngine(state: state)

        let events = engine.tick(now: start.addingTimeInterval(1))

        XCTAssertFalse(events.contains(where: { if case .groundItemSpawned = $0 { return true }; return false }))
        XCTAssertEqual(engine.state.wallet, 100)
        XCTAssertTrue(engine.state.groundItems.isEmpty)
    }

    /// Lv2 每样上限 1：全部已解锁食物各撒 1 个（新语义：种类齐全而不是只买最贵的）
    func testCuckooScattersEveryUnlockedFood() throws {
        var state = try EngineTestSupport.makeState()
        state.wallet = 100
        state.adultsRaised = 20          // 解锁到蜂蜜蛋糕
        state.animals[0].fullness = 30
        state.animals[0].poopCountdown = 10_000
        state.facilities["cuckoo"] = FacilityState(level: 2, nextActionAt: start)
        let engine = try EngineTestSupport.makeEngine(state: state)

        _ = engine.tick(now: start.addingTimeInterval(1))

        var counts: [String: Int] = [:]
        for item in engine.state.groundItems {
            guard case let .food(itemID, _, _) = item.kind else { continue }
            counts[itemID, default: 0] += 1
        }
        XCTAssertEqual(counts, ["carrot": 1, "alfalfa": 1, "apple": 1, "honey_cake": 1])
        XCTAssertEqual(engine.state.wallet, 100 - (5 + 12 + 25 + 45))
    }

    /// 某个种类买不起时只跳过该种类，便宜的照撒（修复"金币不够买最贵食物就完全不喂"）
    func testCuckooSkipsUnaffordableFoodButScattersRest() throws {
        var state = try EngineTestSupport.makeState()
        state.wallet = 30
        state.adultsRaised = 5           // 解锁到苹果（蜂蜜蛋糕未解锁）
        state.animals[0].fullness = 30
        state.animals[0].poopCountdown = 10_000
        state.facilities["cuckoo"] = FacilityState(level: 1, nextActionAt: start)
        let engine = try EngineTestSupport.makeEngine(state: state)

        _ = engine.tick(now: start.addingTimeInterval(1))

        var itemIDs: [String] = []
        for item in engine.state.groundItems {
            guard case let .food(itemID, _, _) = item.kind else { continue }
            itemIDs.append(itemID)
        }
        XCTAssertEqual(itemIDs, ["carrot", "alfalfa"])
        XCTAssertEqual(engine.state.wallet, 30 - (5 + 12))
    }

    /// 满级每种已解锁食物随机撒 1~3 个，地面食物总量不超过 groundMax
    func testCuckooMaxLevelScattersUpToThreePerFood() throws {
        var state = try EngineTestSupport.makeState()
        state.wallet = 10_000
        state.adultsRaised = 20
        state.animals[0].fullness = 30
        state.animals[0].poopCountdown = 10_000
        state.facilities["cuckoo"] = FacilityState(level: 5, nextActionAt: start)
        let engine = try EngineTestSupport.makeEngine(state: state)

        _ = engine.tick(now: start.addingTimeInterval(1))

        let prices = ["carrot": 5, "alfalfa": 12, "apple": 25, "honey_cake": 45]
        var counts: [String: Int] = [:]
        for item in engine.state.groundItems {
            guard case let .food(itemID, _, _) = item.kind else { continue }
            counts[itemID, default: 0] += 1
        }
        var cost = 0
        for (itemID, count) in counts {
            XCTAssertGreaterThanOrEqual(count, 1, "\(itemID) 至少 1 个")
            XCTAssertLessThanOrEqual(count, 3, "\(itemID) 至多 3 个")
            cost += count * prices[itemID]!
        }
        XCTAssertLessThanOrEqual(engine.state.groundItems.count, 12)
        XCTAssertEqual(engine.state.wallet, 10_000 - cost)
    }

    // MARK: - 定时

    func testFacilityDoesNotFireBeforeInterval() throws {
        var state = try EngineTestSupport.makeState()
        state.wallet = 0
        state.animals[0].grownSeconds = 600
        state.animals[0].fullness = 100
        state.animals[0].storedCoins = 50
        state.facilities["beehive"] = FacilityState(level: 1,
                                                    nextActionAt: start.addingTimeInterval(60))
        let engine = try EngineTestSupport.makeEngine(state: state)

        _ = engine.tick(now: start.addingTimeInterval(30))
        XCTAssertEqual(engine.state.wallet, 0)
        XCTAssertEqual(engine.state.animals[0].storedCoins, 50)

        // 到点后：收走满袋 50 + 蜜蜂捡走溢出的那枚 5 金币
        _ = engine.tick(now: start.addingTimeInterval(60))
        XCTAssertEqual(engine.state.wallet, 55)
    }

    func testFacilityTimerIsSetOnFirstTickWhenMissing() throws {
        var state = try EngineTestSupport.makeState()
        state.facilities["beehive"] = FacilityState(level: 1, nextActionAt: nil)
        let engine = try EngineTestSupport.makeEngine(state: state)

        _ = engine.tick(now: start.addingTimeInterval(1))

        XCTAssertEqual(engine.state.facilities["beehive"]?.nextActionAt, start.addingTimeInterval(61))
    }

    // MARK: - Helpers

    private func makeEngine(wallet: Int) throws -> GameEngine {
        var state = try EngineTestSupport.makeState()
        state.wallet = wallet
        return try EngineTestSupport.makeEngine(state: state)
    }
}

private extension Result {
    var failureError: Failure? {
        if case let .failure(error) = self { return error }
        return nil
    }
}
