import Foundation

/// Decoded from `mo status --json`.
struct SystemStatus: Decodable {
    var collectedAt: String?
    var host: String?
    var platform: String?
    var uptime: String?
    var procs: Int?
    var hardware: Hardware?
    var healthScore: Int?
    var healthScoreMsg: String?
    var cpu: CPU?
    var memory: Memory?
    var disks: [Disk]?

    enum CodingKeys: String, CodingKey {
        case collectedAt = "collected_at"
        case host, platform, uptime, procs, hardware
        case healthScore = "health_score"
        case healthScoreMsg = "health_score_msg"
        case cpu, memory, disks
    }

    struct Hardware: Decodable {
        var model: String?
        var cpuModel: String?
        var totalRam: String?
        var diskSize: String?
        var osVersion: String?

        enum CodingKeys: String, CodingKey {
            case model
            case cpuModel = "cpu_model"
            case totalRam = "total_ram"
            case diskSize = "disk_size"
            case osVersion = "os_version"
        }
    }

    struct CPU: Decodable {
        var usage: Double?
        var perCore: [Double]?
        var load1: Double?
        var load5: Double?
        var load15: Double?
        var coreCount: Int?
        var pCoreCount: Int?
        var eCoreCount: Int?

        enum CodingKeys: String, CodingKey {
            case usage
            case perCore = "per_core"
            case load1, load5, load15
            case coreCount = "core_count"
            case pCoreCount = "p_core_count"
            case eCoreCount = "e_core_count"
        }
    }

    struct Memory: Decodable {
        var used: Int64?
        var total: Int64?
        var available: Int64?
        var usedPercent: Double?
        var swapUsed: Int64?
        var swapTotal: Int64?
        var cached: Int64?

        enum CodingKeys: String, CodingKey {
            case used, total, available
            case usedPercent = "used_percent"
            case swapUsed = "swap_used"
            case swapTotal = "swap_total"
            case cached
        }
    }

    struct Disk: Decodable, Identifiable {
        var mount: String
        var device: String?
        var used: Int64?
        var total: Int64?
        var usedPercent: Double?
        var fstype: String?
        var external: Bool?
        var smartStatus: String?
        var purgeable: Int64?

        var id: String { mount }

        enum CodingKeys: String, CodingKey {
            case mount, device, used, total
            case usedPercent = "used_percent"
            case fstype, external
            case smartStatus = "smart_status"
            case purgeable
        }
    }
}
