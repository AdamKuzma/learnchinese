import CoreGraphics
import Foundation

enum JadeCrop: String, CaseIterable, Codable {
    case leek, carrot, potato, cabbage

    var seed: JadeItem {
        switch self {
        case .leek: .leekSeed
        case .carrot: .carrotSeed
        case .potato: .potatoSeed
        case .cabbage: .cabbageSeed
        }
    }
    var produce: JadeItem {
        switch self {
        case .leek: .leek
        case .carrot: .carrot
        case .potato: .potato
        case .cabbage: .cabbage
        }
    }
    var minutes: Int {
        switch self {
        case .leek: 1
        case .carrot: 2
        case .potato: 3
        case .cabbage: 4
        }
    }
    var duration: TimeInterval { Double(minutes * 60) }
    func asset(_ stage: Int) -> String { "n_farm_\(rawValue)_\(stage)" }

    // Recognize the starter village's original decorative vegetables as well.
    static let authored: [String: (crop: JadeCrop, stage: Int)] = {
        var entries: [String: (JadeCrop, Int)] = [
            "n_crop_napa": (.cabbage, 4), "n_crop_cabbage": (.cabbage, 4),
            "n_crop_carrot": (.carrot, 4), "n_crop_scallion": (.leek, 4)
        ]
        for crop in allCases {
            for stage in 0...4 { entries[crop.asset(stage)] = (crop, stage) }
        }
        return entries
    }()
}

struct JadePlant: Codable {
    let crop: JadeCrop
    let planted: TimeInterval
    let object: JadeObject

    func stage(at now: TimeInterval) -> Int {
        Int(min(1, max(0, (now - planted) / crop.duration)) * 4)
    }

    func remaining(at now: TimeInterval) -> Int {
        Int(ceil(max(0, planted + crop.duration - now)))
    }
}

/// Transient overlay on one map. The original artwork stays in the editor
/// even after its playtest counterpart has been harvested and replanted.
struct JadeField: Codable {
    private struct Source: Codable, Equatable {
        let id: UUID
        let asset: String
    }
    private var sources: [JadeCell: Source] = [:]
    private(set) var replaced = Set<UUID>()
    var plants: [JadeCell: JadePlant] = [:]

    init(map: JadeMap, now: TimeInterval) {
        for object in map.objects where object.layer == .nature && object.interaction.isEmpty && object.block.isEmpty {
            guard let (crop, stage) = JadeCrop.authored[object.asset] else { continue }
            let cell = JadeCell(at: CGPoint(x: object.point.x, y: object.point.y - 1))
            guard map.contains(cell), map[cell].surface == "soil", plants[cell] == nil else { continue }
            replaced.insert(object.id)
            sources[cell] = Source(id: object.id, asset: object.asset)
            plants[cell] = JadePlant(crop: crop, planted: now - Double(stage) * crop.duration / 4, object: object)
        }
    }

    /// Start with the latest authored crops. Only replay a harvest or a planting
    /// if its original plot still exists and the editor didn't replace its crop.
    mutating func resume(_ saved: JadeField, on map: JadeMap, paused: TimeInterval) {
        for (cell, source) in sources where saved.sources[cell] == source && saved.plants[cell] == nil {
            plants[cell] = nil
        }
        for (cell, plant) in saved.plants {
            guard map.contains(cell), map[cell].surface == "soil",
                  sources[cell] == saved.sources[cell], map.standable(cell.centre),
                  !map.gates.contains(where: { $0.rect.contains(cell.centre) }) else { continue }
            plants[cell] = JadePlant(crop: plant.crop, planted: plant.planted + paused, object: plant.object)
        }
    }
}

extension JadeWalker {
    func canTend(_ cell: JadeCell, in map: JadeMap) -> Bool {
        let here = JadeCell(at: point)
        guard map.id == mapID, map.contains(here), map.contains(cell), map[cell].surface == "soil",
              map[here].height == map[cell].height, abs(here.x-cell.x) + abs(here.y-cell.y) <= 1,
              !map.gates.contains(where: { $0.rect.contains(cell.centre) }),
              map.standable(cell.centre) else { return false }
        return !map.objects.contains { object in
            guard object.asset.hasPrefix("n_crop_") || object.asset.hasPrefix("n_farm_") else { return false }
            let base = CGPoint(x: object.point.x, y: object.point.y - 1)
            return cell.rect.contains(base) && (JadeCrop.authored[object.asset] == nil ||
                object.layer != .nature || !object.interaction.isEmpty || !object.block.isEmpty)
        }
    }

    func plot(in map: JadeMap) -> JadeCell? {
        let here = JadeCell(at: point)
        let facingCell = JadeCell(here.x + (facing == "side" ? (right ? 1 : -1) : 0),
                                  here.y + (facing == "down" ? 1 : facing == "up" ? -1 : 0))
        if canTend(facingCell, in: map) { return facingCell }
        return canTend(here, in: map) ? here : nil
    }
}
