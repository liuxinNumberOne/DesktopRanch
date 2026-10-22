import Foundation
import GameCore
import os

/// 存档文件 IO：原子写、备份轮换、坏档隔离。所有磁盘操作都在后台串行队列。
final class SaveStore {
    enum LoadResult {
        case empty
        case loaded(SaveFile)
        case corrupted(String)
    }

    private static let logger = Logger(subsystem: "com.kaixin.DesktopRanch", category: "save")

    let directory: URL
    private let queue = DispatchQueue(label: "com.kaixin.DesktopRanch.save")

    init(directory: URL? = nil) {
        if let directory {
            self.directory = directory
        } else if let override = Self.debugDirectoryOverride() {
            self.directory = override
        } else {
            let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            self.directory = support.appendingPathComponent("DesktopRanch", isDirectory: true)
        }
    }

    var saveURL: URL { directory.appendingPathComponent("save.json") }
    var backupURL: URL { directory.appendingPathComponent("save.bak.json") }

    func load() -> LoadResult {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: saveURL.path) || fileManager.fileExists(atPath: backupURL.path) else {
            return .empty
        }

        do {
            let data = try Data(contentsOf: saveURL)
            return .loaded(try SaveCodec.decode(data))
        } catch {
            let primaryError = error
            do {
                let data = try Data(contentsOf: backupURL)
                let file = try SaveCodec.decode(data)
                Self.logger.error("主存档损坏，已用备份恢复：\(String(describing: primaryError), privacy: .public)")
                quarantinePrimarySave()
                return .loaded(file)
            } catch {
                Self.logger.error("主存档与备份均损坏：\(String(describing: error), privacy: .public)")
                quarantinePrimarySave()
                return .corrupted(String(describing: error))
            }
        }
    }

    func write(_ data: Data, completion: (() -> Void)? = nil) {
        let directory = directory
        let saveURL = saveURL
        let backupURL = backupURL
        queue.async {
            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                if let previous = try? Data(contentsOf: saveURL) {
                    try? previous.write(to: backupURL, options: .atomic)
                }
                try data.write(to: saveURL, options: .atomic)
                completion?()
            } catch {
                Self.logger.error("存档写入失败：\(String(describing: error), privacy: .public)")
            }
        }
    }

    /// 退出/休眠时等待队列里的写入完成
    func flush() {
        queue.sync {}
    }

    /// 重置存档：旧档改名留底（save.reset-<时间戳>.json），避免误操作后无法找回
    func reset() {
        queue.sync {
            let fileManager = FileManager.default
            if fileManager.fileExists(atPath: saveURL.path) {
                let stamp = Int(Date().timeIntervalSince1970)
                let archived = directory.appendingPathComponent("save.reset-\(stamp).json")
                try? fileManager.moveItem(at: saveURL, to: archived)
                Self.logger.info("旧存档已归档为 \(archived.lastPathComponent, privacy: .public)")
            }
            try? fileManager.removeItem(at: backupURL)
        }
    }

    /// DEBUG 专用：用 DESKTOPRANCH_SAVE_DIR 指定存档目录，便于隔离测试不碰真实存档
    private static func debugDirectoryOverride() -> URL? {
        #if DEBUG
        if let path = ProcessInfo.processInfo.environment["DESKTOPRANCH_SAVE_DIR"], !path.isEmpty {
            return URL(fileURLWithPath: path, isDirectory: true)
        }
        #endif
        return nil
    }

    private func quarantinePrimarySave() {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: saveURL.path) else { return }
        let stamp = Int(Date().timeIntervalSince1970)
        let target = directory.appendingPathComponent("save.corrupt-\(stamp).json")
        try? fileManager.moveItem(at: saveURL, to: target)
        Self.logger.error("坏档已保留为 \(target.lastPathComponent, privacy: .public)")
    }
}
