import XCTest
@testable import GameCore

/// 贪心机器人校验 GDD 3.9 的前两条节奏目标：
/// 饱腹 < 50 就喂最便宜食物，钱够就买最贵可买动物，栏位满先扩建，钱袋一有就收。
final class EconomySimulationTests: XCTestCase {
    private struct Result {
        let firstAdultAt: TimeInterval?
        /// balance.json5 的 targets 注释是"买得起狐狸"，即金币余额达到狐狸价格
        let foxAffordableAt: TimeInterval?
        let foxBoughtAt: TimeInterval?
    }

    func testStarterPaceReachesTargets() throws {
        let config = try EngineTestSupport.config()
        let result = try simulate(minutes: 30, config: config)

        let adultTime = try XCTUnwrap(result.firstAdultAt, "30 分钟内没有动物成年")
        XCTAssertLessThanOrEqual(adultTime / 60,
                                 config.targets.firstAdultWithinMinutes,
                                 "第一只成年用了 \(String(format: "%.1f", adultTime / 60)) 分钟，目标 \(config.targets.firstAdultWithinMinutes) 分钟")

        let affordableTime = try XCTUnwrap(result.foxAffordableAt, "30 分钟内没攒到狐狸价格")
        let affordableMinutes = affordableTime / 60
        XCTAssertLessThanOrEqual(affordableMinutes,
                                 config.targets.buyFoxWithinMinutes,
                                 "攒到狐狸价格用了 \(String(format: "%.1f", affordableMinutes)) 分钟，目标 \(config.targets.buyFoxWithinMinutes) 分钟")
    }

    // MARK: - 机器人

    private func simulate(minutes: Double, config: GameConfig) throws -> Result {
        let start = EngineTestSupport.now
        var state = try NewGameFactory.make(config: config, now: start, random: SeededRandom(seed: 42))
        state.wallet = 100
        let engine = GameEngine(config: config, state: state, random: SeededRandom(seed: 42))

        var firstAdultAt: TimeInterval?
        var foxAffordableAt: TimeInterval?
        var foxBoughtAt: TimeInterval?
        let foxPrice = engine.price(speciesID: "fox", quality: .common) ?? 400
        let steps = Int(minutes * 60)

        for step in 1...steps {
            let now = start.addingTimeInterval(TimeInterval(step))
            let events = engine.tick(now: now)

            if firstAdultAt == nil,
               events.contains(where: { if case .animalGrewUp = $0 { return true }; return false }) {
                firstAdultAt = now.timeIntervalSince(start)
            }

            collectAndPickUp(engine, now: now)
            feedCheapestIfNeeded(engine, now: now)

            if foxAffordableAt == nil, engine.state.wallet >= foxPrice {
                foxAffordableAt = now.timeIntervalSince(start)
            }

            buyIfPossible(engine, now: now)

            if foxBoughtAt == nil, engine.state.animals.contains(where: { $0.speciesID == "fox" }) {
                foxBoughtAt = now.timeIntervalSince(start)
            }
        }

        return Result(firstAdultAt: firstAdultAt,
                      foxAffordableAt: foxAffordableAt,
                      foxBoughtAt: foxBoughtAt)
    }

    private func collectAndPickUp(_ engine: GameEngine, now: Date) {
        for animalID in engine.state.animals.map(\.id) {
            if let animal = engine.animal(id: animalID), animal.storedCoins > 0 {
                _ = engine.apply(.tapAnimal(animalID), now: now)
            }
        }
        // 照料成本：机器人顺手清便便（金币与便便都点掉）
        for itemID in engine.state.groundItems.map(\.id) {
            guard let item = engine.state.groundItems.first(where: { $0.id == itemID }) else { continue }
            switch item.kind {
            case .coin, .poop:
                _ = engine.apply(.pickUp(itemID), now: now)
            case .food:
                continue
            }
        }
    }

    private func feedCheapestIfNeeded(_ engine: GameEngine, now: Date) {
        guard let food = engine.config.items
            .filter({ $0.enabled && $0.kind == .food && engine.isItemUnlocked($0) })
            .min(by: { $0.price < $1.price }) else { return }
        guard engine.state.wallet >= food.price else { return }

        let assigned = engine.state.groundItems.compactMap { item -> AnimalID? in
            if case let .food(_, assignedTo, _) = item.kind { return assignedTo }
            return nil
        }
        let hungry = engine.state.animals.contains { animal in
            animal.fullness < 50 && !assigned.contains(animal.id)
        }
        guard hungry else { return }

        _ = engine.apply(.dropFood(itemID: food.id), now: now)
    }

    private func buyIfPossible(_ engine: GameEngine, now: Date) {
        if engine.state.animals.count >= engine.state.unlockedSlots {
            if let price = engine.nextSlotPrice, engine.state.wallet >= price {
                _ = engine.apply(.buySlot, now: now)
            }
            return
        }

        let affordable = engine.availableAnimals.compactMap { species -> (String, Int)? in
            guard let price = engine.price(speciesID: species.id, quality: .common),
                  price <= engine.state.wallet else { return nil }
            return (species.id, price)
        }
        guard let best = affordable.max(by: { $0.1 < $1.1 }) else { return }
        if case .failure(let error) = engine.apply(.buyAnimal(speciesID: best.0, quality: .common), now: now) {
            XCTFail("购买 \(best.0) 失败：\(error)")
        }
    }
}
