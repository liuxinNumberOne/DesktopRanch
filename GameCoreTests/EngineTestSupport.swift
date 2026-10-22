import Foundation
@testable import GameCore

enum EngineTestSupport {
    static let now = Date(timeIntervalSince1970: 1_700_000_000)

    static func config() throws -> GameConfig {
        try GameConfigDecoder.decode(TestBalance.data())
    }

    static func makeState(seed: UInt64 = 42) throws -> GameState {
        let config = try config()
        return try NewGameFactory.make(config: config, now: now, random: SeededRandom(seed: seed))
    }

    static func makeEngine(seed: UInt64 = 42,
                           mutate: (inout GameState) -> Void = { _ in }) throws -> GameEngine {
        let config = try config()
        var state = try NewGameFactory.make(config: config, now: now, random: SeededRandom(seed: seed))
        mutate(&state)
        return GameEngine(config: config, state: state, random: SeededRandom(seed: seed))
    }

    static func makeEngine(state: GameState, seed: UInt64 = 42) throws -> GameEngine {
        GameEngine(config: try config(), state: state, random: SeededRandom(seed: seed))
    }
}
