import CoreGraphics
import Foundation

// A cell is 24 world pixels. Positions are measured down and right from the
// north-west corner. A placed sprite's position is its bottom centre (feet).
let jadeUnit = 24

enum JadeTime: String, Codable, CaseIterable {
    case morning = "Morning", midday = "Midday", golden = "Late afternoon", night = "Night"

    var symbol: String {
        switch self {
        case .morning: "sunrise"
        case .midday: "sun.max"
        case .golden: "sunset"
        case .night: "moon.stars"
        }
    }
}

enum JadeLayer: String, Codable, CaseIterable {
    case terrain, ground, buildings, nature, furniture, decor, lighting, characters, collisions, travel

    var canPlace: Bool { self != .terrain && self != .collisions && self != .travel && self != .characters }
    var symbol: String {
        switch self {
        case .terrain: "square.grid.3x3"
        case .ground: "square.split.2x2"
        case .buildings: "building.2"
        case .nature: "tree"
        case .furniture: "chair.lounge"
        case .decor: "shippingbox"
        case .lighting: "lightbulb"
        case .characters: "person.2"
        case .collisions: "shield"
        case .travel: "arrow.triangle.branch"
        }
    }
}

struct JadeCell: Codable, Hashable {
    var x: Int
    var y: Int

    init(_ x: Int, _ y: Int) {
        self.x = x
        self.y = y
    }

    init(at point: CGPoint) {
        x = Int(floor(point.x / CGFloat(jadeUnit)))
        y = Int(floor(point.y / CGFloat(jadeUnit)))
    }

    var rect: CGRect { CGRect(x: x * jadeUnit, y: y * jadeUnit, width: jadeUnit, height: jadeUnit) }
    var centre: CGPoint { CGPoint(x: rect.midX, y: rect.midY) }
    var base: CGPoint { CGPoint(x: rect.midX, y: rect.maxY) }
}

struct JadeTile: Codable, Equatable {
    var surface: String
    var height = 0
    /// nil inherits the surface, true forces a barrier, false opens a path.
    var blocked: Bool?
    var wallFinish: String?
    /// A wall drawn by hand, independent of the automatic floor outline.
    var partition: Bool?
}

struct JadeMeadow: Codable, Equatable {
    enum Growth: String, Codable, CaseIterable {
        case short = "Short", natural = "Natural", lush = "Lush"
    }

    var growth: Growth = .natural
    var seed: UInt32 = 0
}

enum JadeWind: String, Codable, CaseIterable {
    case still = "Still", light = "Light", breeze = "Breeze", strong = "Strong"
}

struct JadeLight: Codable, Equatable {
    var color = "#ffb755"
    var intensity = 0.8
    var radius = 64.0
    var softness = 0.8
    var night = true
}

struct JadeAsset: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var category: String
    var layer: JadeLayer
    /// Source rectangles in atlas pixels, or in the embedded PNG for imports.
    var frames: [[Int]]
    var fps: Double
    var join: Bool
    var block: CGSize
    var light: JadeLight?
    var png: Data?
    /// Atlas IDs in front, right, back, left order. A placed instance stores
    /// its actual view ID, so existing saves and prefab stamping still work.
    var views: [String]?
    var libraryID: String { views?.first ?? id }
    var defaultBlock: CGRect {
        CGRect(x: -block.width / 2, y: -block.height, width: block.width, height: block.height)
    }
    var width: Int { frames[0][2] }
    var height: Int { frames[0][3] }
}

struct JadeObject: Codable, Identifiable, Equatable {
    var id = UUID()
    var asset: String
    var point: CGPoint
    var layer: JadeLayer
    var flipped = false
    var depth = 0.0
    var block: CGRect
    var light: JadeLight?
    var interaction = ""
    var offset = CGPoint.zero
    var properties: [String: String] = [:]

    init(_ entry: JadeAsset, at point: CGPoint) {
        asset = entry.id
        layer = entry.layer
        self.point = point
        light = entry.light
        block = entry.defaultBlock
        switch asset {
        case "n_stick", "n_stick_fork": interaction = "木棍 · Stick"
        case "i_broken_chair": interaction = "椅子 · Chair"
        case "i_broken_table": interaction = "桌子 · Table"
        case "i_broken_bed": interaction = "床 · Bed"
        default: break
        }
    }

    // Rendering proxy only: take part in the same depth and shadow passes as
    // scenery. The character and their schedule remain the single source of truth.
    init(_ resident: JadeResident) {
        id = resident.id
        asset = ""
        layer = .characters
        point = resident.point
        block = CGRect(x: -6, y: -4, width: 12, height: 8)
    }

    var footprint: CGRect { block.offsetBy(dx: point.x, dy: point.y) }
    var target: CGPoint { CGPoint(x: point.x + offset.x, y: point.y + offset.y) }
    var z: Double { point.y + depth + (layer == .ground ? -10000 : 0) }

    func bounds(_ entry: JadeAsset) -> CGRect {
        let w = CGFloat(entry.width), h = CGFloat(entry.height)
        return CGRect(x: point.x - w / 2, y: point.y - h, width: w, height: h)
    }
}

struct JadeGate: Codable, Identifiable, Equatable {
    var id = UUID()
    var cell: JadeCell
    var columns = 1
    var rows = 1
    var destination: UUID
    var arrival: JadeCell
    // Older gates collapse the whole entrance to a single arrival tile.
    // Matched gates store the north-west corner of the landing area.
    var matchTiles: Bool?
    var returnID: UUID?

    var matchesTiles: Bool { matchTiles == true || returnID != nil }
    var arrivalColumns: Int { matchesTiles ? columns : 1 }
    var arrivalRows: Int { matchesTiles ? rows : 1 }

    func landing(from entry: JadeCell) -> JadeCell {
        guard matchesTiles else { return arrival }
        return JadeCell(arrival.x + entry.x - cell.x, arrival.y + entry.y - cell.y)
    }

    func fits(in target: JadeMap) -> Bool {
        target.contains(arrival) && arrival.x <= target.columns - arrivalColumns
            && arrival.y <= target.rows - arrivalRows
    }

    func reverse(from source: UUID) -> JadeGate? {
        guard let returnID else { return nil }
        return JadeGate(id: returnID, cell: arrival, columns: columns, rows: rows,
                        destination: source, arrival: cell, matchTiles: matchTiles, returnID: id)
    }

    var rect: CGRect {
        CGRect(origin: cell.rect.origin, size: CGSize(width: columns * jadeUnit, height: rows * jadeUnit))
    }
}

struct JadeMap: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var group = ""
    var published = false
    var time = JadeTime.midday
    var columns: Int
    var rows: Int
    var base: String
    var tiles: [JadeTile]
    var objects: [JadeObject] = []
    var gates: [JadeGate] = []
    var spawn: JadeCell
    var properties: [String: String] = [:]
    // Older version-1 maps omit these cosmetic settings.
    var interior: JadeInterior?
    private var meadowSettings: JadeMeadow?
    var meadow: JadeMeadow {
        get { meadowSettings ?? JadeMeadow() }
        set { meadowSettings = newValue }
    }
    private var windLevel: JadeWind?
    var wind: JadeWind {
        get { windLevel ?? .light }
        set { windLevel = newValue == .light ? nil : newValue }
    }

    init(_ name: String, columns: Int, rows: Int, base: String = "grass") {
        self.name = name
        self.columns = columns
        self.rows = rows
        self.base = base
        tiles = Array(repeating: JadeTile(surface: base), count: columns * rows)
        spawn = JadeCell(columns / 2, rows / 2)
    }

    var bounds: CGRect { CGRect(x: 0, y: 0, width: columns * jadeUnit, height: rows * jadeUnit) }
    func contains(_ c: JadeCell) -> Bool { c.x >= 0 && c.y >= 0 && c.x < columns && c.y < rows }
    func index(_ c: JadeCell) -> Int { c.y * columns + c.x }
    subscript(_ cell: JadeCell) -> JadeTile {
        get { tiles[index(cell)] }
        set { tiles[index(cell)] = newValue }
    }

    func duplicate() -> Self {
        var copy = self
        copy.id = UUID()
        copy.name += " copy"
        copy.published = false
        let ids = Dictionary(uniqueKeysWithValues: gates.map { ($0.id, UUID()) })
        for i in copy.gates.indices {
            copy.gates[i].id = ids[gates[i].id]!
            if gates[i].destination == id {
                copy.gates[i].destination = copy.id
                copy.gates[i].returnID = gates[i].returnID.flatMap { ids[$0] }
            } else if gates[i].returnID != nil {
                // A draft copy must never own the original's return gate.
                copy.gates[i].matchTiles = true
                copy.gates[i].returnID = nil
            }
        }
        return copy
    }

    func flood(at cell: JadeCell, replacingWith surface: String) -> [JadeCell] {
        guard contains(cell), !hasPartition(cell), self[cell].surface != surface else { return [] }
        let original = self[cell].surface
        var queue = [cell], seen: Set<JadeCell> = [cell], i = 0
        while i < queue.count {
            let c = queue[i]
            i += 1
            for p in [JadeCell(c.x + 1, c.y), JadeCell(c.x - 1, c.y),
                      JadeCell(c.x, c.y + 1), JadeCell(c.x, c.y - 1)]
            where contains(p) && !hasPartition(p) && self[p].surface == original && seen.insert(p).inserted {
                queue.append(p)
            }
        }
        return queue
    }
}

struct JadePrefab: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var objects: [JadeObject]
}

struct JadeIssue: LocalizedError {
    var errorDescription: String?
    init(_ reason: String) { errorDescription = reason }
}

struct JadeWorld: Codable, Equatable {
    var version = 1
    var isPublication: Bool?
    var name: String
    var start: UUID
    var maps: [JadeMap]
    var questLocations: JadeQuestMaps.Locations?
    var imports: [JadeAsset] = []
    var favorites: [String] = []
    var collections: [String: [String]] = [:]
    var prefabs: [JadePrefab] = []
    private var cast: [JadeCharacter]?
    var characters: [JadeCharacter] {
        get { cast ?? [] }
        set { cast = newValue }
    }

    init(name: String, map: JadeMap) {
        self.name = name
        maps = [map]
        start = map.id
    }

    func map(_ id: UUID) -> JadeMap? { maps.first { $0.id == id } }

    static func read(_ url: URL, art: JadeArt) throws -> Self {
        let data = try Data(contentsOf: url)
        let world = try JSONDecoder().decode(Self.self, from: data)
        try world.checkStructure(art: art)
        return world
    }

    func write(_ url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(self).write(to: url, options: .atomic)
    }

    func checkStructure(art: JadeArt) throws {
        guard version == 1 else { throw JadeIssue("Unsupported world version \(version).") }
        guard map(start) != nil, Set(maps.map(\.id)).count == maps.count,
              Set(prefabs.map(\.id)).count == prefabs.count else {
            throw JadeIssue("The start map is missing or identifiers are duplicated.")
        }
        var assets = art.builtins
        for item in imports {
            guard assets[item.id] == nil, let png = item.png, let image = JadeArt.decode(png),
                  !item.frames.isEmpty, item.frames.count <= 256, (0...60).contains(item.fps), !item.join, item.views == nil,
                  (item.layer.canPlace || item.layer == .terrain),
                  item.frames.allSatisfy({ frame in
                      frame.count == 4 && (1...1024).contains(frame[2]) && (1...1024).contains(frame[3])
                          && frame[0] >= 0 && frame[0] <= image.width - frame[2]
                          && frame[1] >= 0 && frame[1] <= image.height - frame[3]
                  }) else { throw JadeIssue("Unreadable imported artwork: \(item.name).") }
            assets[item.id] = item
        }
        func checkObjects(_ objects: [JadeObject]) throws {
            guard Set(objects.map(\.id)).count == objects.count,
                  objects.allSatisfy({ object in
                      object.layer.canPlace && assets[object.asset]?.layer.canPlace == true
                          && abs(object.point.x) < 100_000 && abs(object.point.y) < 100_000
                  }) else { throw JadeIssue("Invalid object or missing sprite.") }
        }
        for prefab in prefabs { try checkObjects(prefab.objects) }
        for map in maps {
            guard (1...160).contains(map.rows), (1...160).contains(map.columns),
                  map.tiles.count == map.columns * map.rows, map.contains(map.spawn),
                  assets[map.base]?.layer == .terrain,
                  map.interior.map({ assets[$0.wall]?.isRoomWall == true && (0...1).contains($0.ambient) }) ?? true,
                  map.tiles.allSatisfy({ tile in
                      (0...8).contains(tile.height) && assets[tile.surface]?.layer == .terrain &&
                          (tile.wallFinish.map { assets[$0]?.isRoomWall == true } ?? true)
                  }),
                  Set(map.gates.map(\.id)).count == map.gates.count else {
                throw JadeIssue("Invalid tile, spawn or connection in \(map.name).")
            }
            for gate in map.gates {
                guard map.contains(gate.cell), (1...160).contains(gate.columns), (1...160).contains(gate.rows),
                      map.bounds.contains(gate.rect), let target = self.map(gate.destination), gate.fits(in: target) else {
                    throw JadeIssue("\(map.name): a travel zone or its arrival is outside the map.")
                }
                if let back = gate.reverse(from: map.id),
                   back.id == gate.id || !target.gates.contains(back) {
                    throw JadeIssue("\(map.name) ↔ \(target.name): mismatched return connection.")
                }
            }
            try checkObjects(map.objects)
        }
        try checkCharacters(placements: false)
    }

    /// Keep the source document intact. A broken route must never silently
    /// ship, and art used only in drafts shouldn't be in the game payload.
    func publication(art: JadeArt) throws -> Self {
        var result = self
        result.isPublication = true
        result.maps.removeAll { !$0.published }
        if cast != nil {
            let ready = Set(result.maps.map(\.id))
            result.characters = characters.compactMap { npc in
                var copy = npc
                copy.schedule.removeAll { !ready.contains($0.mapID) }
                return copy.schedule.isEmpty ? nil : copy
            }
        }
        guard result.map(start) != nil else { throw JadeIssue("Mark the starting map as Ready before publishing.") }
        var used: Set<String> = []
        for map in result.maps {
            used.insert(map.base)
            used.formUnion(map.tiles.map(\.surface))
            used.formUnion(map.objects.map(\.asset))
            guard map.standable(map.spawn.centre) else { throw JadeIssue("\(map.name): the spawn is blocked.") }
            for (i, gate) in map.gates.enumerated() {
                guard let target = result.map(gate.destination) else {
                    throw JadeIssue("\(map.name) connects to a draft. Mark the destination Ready or remove the connection.")
                }
                guard !map.gates.prefix(i).contains(where: { $0.rect.intersects(gate.rect) }) else {
                    throw JadeIssue("\(map.name): travel zones overlap.")
                }
                if let issue = gate.obstruction(from: map, to: target) {
                    throw JadeIssue("\(map.name) → \(target.name): \(issue)")
                }
            }
        }
        var reached: Set<UUID> = [start]
        var remaining = [start]
        while let id = remaining.popLast(), let map = result.map(id) {
            for gate in map.gates where reached.insert(gate.destination).inserted {
                remaining.append(gate.destination)
            }
        }
        if let isolated = result.maps.first(where: { !reached.contains($0.id) }) {
            throw JadeIssue("\(isolated.name) has no route from the starting map. Connect it or move it to drafts.")
        }
        result.prefabs = []
        result.collections = [:]
        result.favorites = []
        result.imports.removeAll { !used.contains($0.id) }
        try result.checkStructure(art: art)
        try result.checkCharacters(placements: true)
        return result
    }
}
