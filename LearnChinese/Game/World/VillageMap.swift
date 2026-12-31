//
//  VillageMap.swift
//  LearnChinese
//
//  A place in the village, loaded from Game/Maps/vg_map_<id>.json: where feet can go, where doors lead,
//  where people stand and which things can be looked at.
//
//  All coordinates are pixels of the scene image, measured from its top-left corner with y pointing down.
//

import Foundation

nonisolated struct VillageRect: Codable, Sendable, Equatable {
    var x: Double
    var y: Double
    var width: Double
    var height: Double

    init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    /// Stored in the map files as `[x, y, width, height]`.
    init(from decoder: Decoder) throws {
        var values = try decoder.unkeyedContainer()
        x = try values.decode(Double.self)
        y = try values.decode(Double.self)
        width = try values.decode(Double.self)
        height = try values.decode(Double.self)
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.unkeyedContainer()
        try values.encode(contentsOf: [x, y, width, height])
    }

    var midX: Double { x + width / 2 }
    var midY: Double { y + height / 2 }
    var maxX: Double { x + width }
    var maxY: Double { y + height }
    var area: Double { width * height }

    func contains(_ px: Double, _ py: Double) -> Bool {
        px >= x && px <= maxX && py >= y && py <= maxY
    }

    func insetBy(_ amount: Double) -> VillageRect {
        VillageRect(x: x + amount, y: y + amount, width: width - amount * 2, height: height - amount * 2)
    }

    /// Distance from a point to the nearest edge of the rectangle; zero inside it.
    func distance(to px: Double, _ py: Double) -> Double {
        let dx = max(x - px, 0, px - maxX)
        let dy = max(y - py, 0, py - maxY)
        return (dx * dx + dy * dy).squareRoot()
    }
}

nonisolated struct VillageMap: Codable, Sendable {
    struct Title: Codable, Sendable {
        let zh: String
        let en: String
    }

    struct Spawn: Codable, Sendable {
        let x: Double
        let y: Double
        let facing: String
    }

    struct Exit: Codable, Sendable {
        let rect: VillageRect
        let to: String
        let spawn: String
        let label: String
        let labelAt: [Double]
    }

    struct Person: Codable, Sendable {
        let slot: String
        let npc: String
        let x: Double
        let y: Double
        /// Where the player has to stand to talk, for people behind a counter.
        let reach: VillageRect?
    }

    struct Spot: Codable, Sendable {
        let id: String
        let word: String?
        /// The object in the scene art.
        let rect: VillageRect?
        /// Where the player has to stand to reach it, when that is not simply "next to it".
        let stand: VillageRect?
        let reach: Double?
        /// For props drawn on top of the scene: image name, bottom-centre position and width.
        let sprite: String?
        let at: [Double]?
        let width: Double?

        /// The area the object covers, for props worked out from where they stand.
        var bounds: VillageRect {
            if let rect { return rect }
            let width = width ?? 32
            let x = at?.first ?? 0
            let y = at?.last ?? 0
            return VillageRect(x: x - width / 2, y: y - width * 0.8, width: width, height: width * 0.8)
        }

        /// The part of a prop that feet cannot walk through.
        var footprint: VillageRect? {
            guard sprite != nil, let at, at.count == 2 else { return nil }
            let width = width ?? 32
            return VillageRect(x: at[0] - width / 2 + 5, y: at[1] - 9, width: width - 10, height: 9)
        }
    }

    struct Zone: Codable, Sendable {
        let id: String
        let word: String
        let rects: [VillageRect]
    }

    struct Occluder: Codable, Sendable {
        let rect: VillageRect
        let baseY: Double
    }

    /// How an apartment changes once it is the player's furnished home.
    struct Home: Codable, Sendable {
        let image: String
        let block: [VillageRect]
        let spots: [Spot]
    }

    let id: String
    let title: Title
    let image: String
    let size: [Double]
    let characterScale: Double
    let walk: [VillageRect]
    let block: [VillageRect]
    let spawns: [String: Spawn]
    let exits: [Exit]
    let npcs: [Person]
    let spots: [Spot]
    let zones: [Zone]
    let occluders: [Occluder]
    let home: Home?

    var width: Double { size[0] }
    var height: Double { size[1] }

    func image(home isHome: Bool) -> String {
        isHome ? (home?.image ?? image) : image
    }

    func blockers(home isHome: Bool) -> [VillageRect] {
        isHome ? (home?.block ?? block) : block
    }

    func spots(home isHome: Bool) -> [Spot] {
        isHome ? (home?.spots ?? spots) : spots
    }

    func zone(at x: Double, _ y: Double) -> Zone? {
        zones.first { zone in zone.rects.contains { $0.contains(x, y) } }
    }

    func exit(at x: Double, _ y: Double) -> Exit? {
        exits.first { $0.rect.contains(x, y) }
    }

    // MARK: - Walking

    /// Whether someone can stand at a point: both feet on the floor, and neither inside furniture, a person or a prop.
    /// Checking a foot on each side keeps shoulders out of the walls and wardrobes to the left and right.
    func canStand(at x: Double, _ y: Double, blockers: [VillageRect]) -> Bool {
        let stance = 5 * characterScale
        for footX in [x - stance, x + stance] {
            guard walk.contains(where: { $0.contains(footX, y) }) else { return false }
            if blockers.contains(where: { $0.contains(footX, y) }) { return false }
        }
        return true
    }

    /// The space a standing person takes up on the floor.
    func footprint(of person: Person) -> VillageRect {
        let half = 8 * characterScale
        return VillageRect(x: person.x - half, y: person.y - 5 * characterScale, width: half * 2, height: 8 * characterScale)
    }

    // MARK: - Reaching things

    func canTalk(to person: Person, from x: Double, _ y: Double) -> Bool {
        if let reach = person.reach {
            return reach.contains(x, y)
        }
        let dx = (x - person.x) / (26 * characterScale)
        let dy = (y - person.y) / (20 * characterScale)
        return dx * dx + dy * dy <= 1
    }

    func canReach(_ spot: Spot, from x: Double, _ y: Double) -> Bool {
        if let stand = spot.stand {
            return stand.insetBy(-3).contains(x, y)
        }
        let reach = spot.reach ?? (spot.sprite == nil ? 12 : 14) * characterScale
        return spot.bounds.distance(to: x, y) <= reach
    }
}

nonisolated enum VillageMaps {
    static let ids = ["village", "garden", "office", "shop", "apartmentA", "apartmentB"]

    private static let cache: [String: VillageMap] = {
        var maps: [String: VillageMap] = [:]
        for id in ids {
            guard let url = Bundle.main.url(forResource: "vg_map_\(id)", withExtension: "json"),
                  let data = try? Data(contentsOf: url),
                  let map = try? JSONDecoder().decode(VillageMap.self, from: data)
            else { continue }
            maps[id] = map
        }
        return maps
    }()

    static func map(_ id: String) -> VillageMap? {
        cache[id]
    }
}
