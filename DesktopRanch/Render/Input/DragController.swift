import CoreGraphics
import Foundation
import GameCore

/// 手势识别：把"按下-移动-抬起"解析成 点击 或 拖拽（GDD D5）。
/// 规则：0.25s 内抬起且位移 < 4pt = 点击；否则进入拖拽，拖拽期间每 0.5s 掉一枚币。
/// 只做判定，不碰节点与游戏状态。
final class DragController {
    static let tapMaxDuration: TimeInterval = 0.25
    static let dragThreshold: CGFloat = 4

    /// 掉币间隔来自 balance.json5 的 coins.dragDropEverySeconds，按下时由场景注入。
    private var dropInterval: TimeInterval = 0.5

    enum PressResult: Equatable {
        case none
        case tap(AnimalID)
        case dragEnded(AnimalID)
    }

    struct DragUpdate {
        var followX: CGFloat?
        var shouldDropCoin = false
    }

    private(set) var pressedAnimalID: AnimalID?
    private var startPoint: CGPoint = .zero
    private var pressedAt: TimeInterval = 0
    private var lastDropAt: TimeInterval = 0
    private var isDragging = false

    var isDraggingAnimal: Bool { isDragging }

    func beginPress(animalID: AnimalID,
                    at point: CGPoint,
                    now: TimeInterval,
                    dropInterval: TimeInterval) {
        pressedAnimalID = animalID
        startPoint = point
        pressedAt = now
        lastDropAt = now
        self.dropInterval = max(0.01, dropInterval)
        isDragging = false
    }

    /// 返回需要跟随的 x；首次越过阈值时开始拖拽
    func updateDrag(to point: CGPoint, now: TimeInterval) -> DragUpdate {
        guard pressedAnimalID != nil else { return DragUpdate() }
        guard isDragging || abs(point.x - startPoint.x) >= Self.dragThreshold
                || abs(point.y - startPoint.y) >= Self.dragThreshold else {
            return DragUpdate()
        }

        isDragging = true
        var update = DragUpdate()
        update.followX = point.x
        if now - lastDropAt >= dropInterval {
            lastDropAt = now
            update.shouldDropCoin = true
        }
        return update
    }

    func endPress(at point: CGPoint, now: TimeInterval) -> PressResult {
        defer {
            pressedAnimalID = nil
            isDragging = false
        }
        guard let animalID = pressedAnimalID else { return .none }
        if isDragging {
            return .dragEnded(animalID)
        }
        let moved = abs(point.x - startPoint.x) >= Self.dragThreshold
            || abs(point.y - startPoint.y) >= Self.dragThreshold
        guard !moved, now - pressedAt <= Self.tapMaxDuration else {
            return .dragEnded(animalID)
        }
        return .tap(animalID)
    }

    func cancel() {
        pressedAnimalID = nil
        isDragging = false
    }
}
