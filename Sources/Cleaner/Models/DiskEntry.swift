import Foundation

/// Decoded from `analyze-go -json <path>`.
struct AnalyzeResult: Decodable {
    var path: String
    var overview: Bool?
    var entries: [DiskEntry]
}

struct DiskEntry: Decodable, Identifiable {
    var name: String
    var path: String
    var size: Int64
    var isDir: Bool
    var lastAccess: String?

    var id: String { path }

    enum CodingKeys: String, CodingKey {
        case name, path, size
        case isDir = "is_dir"
        case lastAccess = "last_access"
    }
}
