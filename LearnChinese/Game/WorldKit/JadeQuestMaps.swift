import CoreGraphics
import Foundation

extension JadeMap {
    // Search from the spawn, not from the boundary: a visible path across
    // a river or behind an existing gate isn't necessarily reachable.
    func cottageTrail() -> (exit: JadeCell, landing: JadeCell)? {
        var queue = [spawn], seen: Set<JadeCell> = [spawn], cursor = 0
        var fallback: (JadeCell, JadeCell)?
        var path: (JadeCell, JadeCell)?
        while cursor < queue.count {
            let c = queue[cursor]
            cursor += 1
            // The search can reach the last row sideways first. Check the
            // southbound connection even if its destination was already seen.
            if c.y == rows-2 {
                let exit = JadeCell(c.x, rows-1)
                if self[exit].surface != "soil", !gates.contains(where: { $0.rect.contains(exit.centre) }),
                   canWalk(from: c, to: exit), standable(c.centre) {
                    if self[exit].surface == "path" {
                        if [-1,1].allSatisfy({ dx in
                            let side = JadeCell(exit.x+dx, exit.y)
                            return contains(side) && self[side].surface == "path"
                        }) { return (exit, c) }
                        if path == nil { path = (exit, c) }
                    } else if fallback == nil { fallback = (exit, c) }
                }
            }
            for next in [JadeCell(c.x,c.y+1), JadeCell(c.x-1,c.y), JadeCell(c.x+1,c.y), JadeCell(c.x,c.y-1)] {
                guard contains(next), !seen.contains(next), !gates.contains(where: { $0.rect.contains(next.centre) }),
                      canWalk(from: c, to: next) else { continue }
                seen.insert(next)
                queue.append(next)
            }
        }
        return path ?? fallback
    }

    func damage(at cell: JadeCell) -> String? {
        guard contains(cell) else { return nil }
        if let base = wallBase(at: cell) {
            return ["a_inside_ivory_worn", "a_inside_ivory_broken"].contains(self[base].wallFinish ?? "") ? "墙壁" : nil
        }
        return ["wood_worn", "wood_broken"].contains(self[cell].surface) ? "地板" : nil
    }
}

extension JadeObject {
    var material: String? {
        if asset == "n_stick" || asset == "n_stick_fork" || interaction == "木棍 · Stick" { return "木棍" }
        if interaction == "竹子 · Bamboo" { return "竹子" }
        return nil
    }
}

extension JadeWorld {
    /// Add normal, editable maps once. The IDs, not names or gate positions,
    /// identify the quest locations after edits, renames and publication.
    @discardableResult
    mutating func installCottage(art: JadeArt, legacy: JadeCheckpoint? = nil) -> Bool {
        guard questLocations == nil, let index = maps.firstIndex(where: { $0.id == start }),
              maps[index].interior == nil, let (exit, landing) = maps[index].cottageTrail() else { return false }
        var pair = JadeQuestMaps(art: art)
        if let old = legacy?.home {
            // Keep crop and player map references. A checkpoint contains only
            // remaining pickups, whereas the editor needs the entire layout.
            pair.cottage.id = old.cottage.id
            pair.yard.id = old.yard.id
            pair.cottage.gates[0].destination = pair.yard.id
            pair.yard.gates[0].destination = pair.cottage.id
        }
        guard map(pair.cottage.id) == nil, map(pair.yard.id) == nil else { return false }
        pair.cottage.group = "Settling In"
        pair.yard.group = "Settling In"
        pair.cottage.published = maps[index].published
        pair.yard.published = maps[index].published
        maps[index].gates.append(JadeGate(cell: exit, destination: pair.yard.id, arrival: JadeCell(9, 12)))
        if let asset = art.entries["s_cottage_trail"] {
            var sign = JadeObject(asset, at: exit.base)
            sign.interaction = "小屋 · Cottage"
            maps[index].objects.append(sign)
        }
        pair.yard.gates.append(JadeGate(cell: JadeCell(9, 13), destination: start, arrival: landing))
        questLocations = JadeQuestMaps.Locations(cottage: pair.cottage.id, yard: pair.yard.id,
            originalPickups: Dictionary(uniqueKeysWithValues: pair.yard.objects.filter { $0.material != nil }.map { ($0.id, $0.point) }))
        maps += [pair.cottage, pair.yard]
        return true
    }
}

struct JadeQuestMaps: Codable {
    struct Locations: Codable, Equatable {
        let cottage: UUID
        let yard: UUID
        // Used only to translate old generated-yard saves on first play.
        let originalPickups: [UUID: CGPoint]
    }

    init?(world: JadeWorld) {
        guard let ids = world.questLocations, let room = world.map(ids.cottage),
              let garden = world.map(ids.yard) else { return nil }
        cottage = room
        yard = garden
    }

    var cottage: JadeMap
    var yard: JadeMap
    var visitorCells: [JadeCell] { [JadeCell(5, 7), JadeCell(7, 10), JadeCell(11, 10)] }

    private static let chair = JadeCell(5, 5)
    private static let planter = JadeCell(7, 2)

    init(art: JadeArt) {
        var room = JadeMap("旧屋 · Old cottage", columns: 9, rows: 8, base: "wood")
        var garden = JadeMap("小院 · Cottage yard", columns: 17, rows: 14)
        room.spawn = JadeCell(4, 6)
        garden.spawn = JadeCell(8, 6)
        room.gates = [JadeGate(cell: JadeCell(4, 7), destination: garden.id, arrival: garden.spawn)]
        garden.gates = [JadeGate(cell: JadeCell(8, 5), destination: room.id, arrival: room.spawn)]

        room.interior = JadeInterior(wall: "a_inside_ivory", timber: .walnut, ambientLight: 0.48)
        for x in [1, 7] {
            room[JadeCell(x, 1)].wallFinish = "a_inside_ivory_worn"
        }
        room[JadeCell(4, 1)].wallFinish = "a_inside_ivory_broken"
        for (x, y) in [(2, 2), (3, 3), (4, 3), (3, 4), (6, 4), (1, 5), (2, 5), (6, 6), (7, 6)] {
            room[JadeCell(x, y)].surface = "wood_worn"
        }
        for (x, y) in [(3, 3), (1, 5), (6, 6)] { room[JadeCell(x, y)].surface = "wood_broken" }
        func indoors(_ id: String, _ cell: JadeCell, _ label: String = "", depth: Double = 0) {
            guard let asset = art.entries[id] else { return }
            var object = JadeObject(asset, at: cell.base)
            object.interaction = label
            object.depth = depth
            room.objects.append(object)
        }
        indoors("room_window_pearl", JadeCell(2, 1))
        indoors("i_broken_bed", JadeCell(1, 4), "床 · Bed")
        indoors("i_broken_table", JadeCell(6, 3), "桌子 · Table")
        indoors("i_broken_chair", Self.chair, "椅子 · Chair")
        indoors("n_leaves", JadeCell(3, 6))
        indoors("n_leaves", JadeCell(7, 4))

        garden.meadow = JadeMeadow(growth: .lush, seed: 731)
        garden.wind = .breeze
        func outdoors(_ id: String, _ x: Int, _ y: Int, _ label: String = "", depth: Double = 0) {
            guard let asset = art.entries[id] else { return }
            var object = JadeObject(asset, at: JadeCell(x, y).base)
            object.interaction = label
            object.depth = depth
            garden.objects.append(object)
        }
        // The thatch projects one tile beyond the clay walls on both sides.
        for x in 5...11 {
            outdoors("a_roof_thatch", x, 2, depth: 48)
            guard (6...10).contains(x) else { continue }
            for y in 1...4 { garden[JadeCell(x, y)].blocked = true }
            outdoors("a_wall_clay", x, 4)
            if x == 7 || x == 9 { outdoors("a_window_round_lit", x, 4, depth: 1) }
        }
        outdoors("a_door_cottage", 8, 4, depth: 1)
        outdoors("a_lantern", 6, 4, depth: 1)
        outdoors("s_barrel_water", 10, 5)
        outdoors("s_firewood", 5, 5)
        garden[JadeCell(8, 5)].surface = "flag"
        for y in 6...12 {
            garden[JadeCell(y < 9 ? 8 : 9, y)].surface = "path"
        }
        garden[JadeCell(8, 9)].surface = "path"
        for y in 6...8 {
            for x in 9...11 { garden[JadeCell(x, y)].surface = "soil" }
        }

        for x in [0, 1, 2, 3, 5, 6, 7, 11, 12, 13, 14, 15, 16] {
            outdoors("a_fence_split", x, 13)
        }
        for (id, x, y) in [
            ("n_pine", 1, 4), ("n_maple_gold", 4, 3), ("n_bamboo_grove", 13, 4),
            ("n_bamboo", 15, 5), ("n_willow_young", 1, 10), ("n_plum_red", 15, 10),
            ("n_rock_moss", 2, 5), ("n_fern", 3, 5), ("n_hydrangea", 5, 4),
            ("n_azalea", 11, 4), ("n_shrub", 16, 7), ("n_stump_moss", 3, 9),
            ("n_leaves_maple", 3, 4), ("n_leaves", 4, 10), ("n_fern_small", 12, 8),
            ("n_grass_gold", 4, 13), ("n_grass_foxtail", 8, 13), ("n_camellia", 14, 13)
        ] { outdoors(id, x, y) }
        for (x, y) in [(0, 6), (1, 7), (4, 6), (6, 9), (2, 12), (5, 12),
                       (12, 5), (16, 8), (13, 10), (12, 12), (15, 12)] {
            outdoors("n_grass_tall", x, y)
        }
        for (x, y) in [(3, 7), (6, 8), (4, 11), (8, 12), (12, 11), (13, 8)] {
            outdoors(x.isMultiple(of: 2) ? "n_stick" : "n_stick_fork", x, y, "木棍 · Stick")
        }
        outdoors("n_bamboo_shoot", 13, 5, "竹子 · Bamboo")
        outdoors("n_bamboo_shoots", 14, 7, "竹子 · Bamboo")
        cottage = room
        yard = garden
    }

    mutating func furnish(new: Bool, art: JadeArt) {
        guard let seat = art.entries[new ? "i_armchair_jade" : "i_chair_right"] else { return }
        if let index = cottage.objects.firstIndex(where: { $0.asset == "i_broken_chair" }) {
            cottage.objects[index].interaction = ""
            cottage.objects[index].asset = seat.id
            cottage.objects[index].layer = seat.layer
            cottage.objects[index].block = seat.defaultBlock
        }
    }

    mutating func decorate(art: JadeArt) {
        guard let plant = art.entries["n_pot_peony"] else { return }
        let cells = [Self.planter] + cottage.tiles.indices.map { JadeCell($0 % cottage.columns, $0 / cottage.columns) }
        guard let cell = cells.first(where: { cell in
            cottage.contains(cell) && cell != cottage.spawn && cottage.standable(cell.centre)
                && !cottage.gates.contains { $0.rect.contains(cell.centre) }
                && !cottage.objects.contains { $0.point == cell.base }
        }) else { return }
        cottage.objects.append(JadeObject(plant, at: cell.base))
    }
}
