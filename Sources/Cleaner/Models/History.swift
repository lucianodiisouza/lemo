import Foundation

/// Decoded from `mo history --json`.
struct History: Decodable {
    var sessions: [Session]

    struct Session: Decodable, Identifiable {
        var command: String
        var startedAt: String?
        var endedAt: String?
        var items: Int?
        var size: String?
        var operationCount: Int?
        var failedTasks: Int?
        var actions: Actions?

        var id: String { (startedAt ?? "") + command }

        enum CodingKeys: String, CodingKey {
            case command
            case startedAt = "started_at"
            case endedAt = "ended_at"
            case items, size
            case operationCount = "operation_count"
            case failedTasks = "failed_tasks"
            case actions
        }
    }

    struct Actions: Decodable {
        var removed: Int?
        var trashed: Int?
        var skipped: Int?
        var failed: Int?
        var rebuilt: Int?
        var other: Int?
    }
}
