import CoreGraphics
import GameCore

/// 中键跟随：只保存"跟着谁"，每帧由场景把光标 x 换算成目标位置。
final class FollowController {
    private(set) var followedAnimalID: AnimalID?

    func toggle(animalID: AnimalID) {
        followedAnimalID = (followedAnimalID == animalID) ? nil : animalID
    }

    func stop() {
        followedAnimalID = nil
    }

    func isFollowing(_ animalID: AnimalID) -> Bool {
        followedAnimalID == animalID
    }
}
