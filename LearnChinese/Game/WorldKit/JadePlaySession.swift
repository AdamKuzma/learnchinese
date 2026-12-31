import CoreGraphics
import Foundation
import Observation

/// New saves use the editor's maps. `home` is retained for legacy checkpoints.
struct JadeCheckpoint: Codable {
    let version: Int
    let savedAt: TimeInterval
    let minutes: Int
    let player: JadeWalker
    let encounters: JadeEncounters
    let bag: JadeBag
    let home: JadeQuestMaps?
    let guests: [String: UUID]
    let rentalRoom: JadeMap?

    static func read(_ url: URL) throws -> Self? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let save = try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
        guard save.version == 1 else { throw JadeIssue("Unsupported playtest save version.") }
        return save
    }

    func write(_ url: URL) throws {
        let data = try JSONEncoder().encode(self)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}

/// Owned by Studio while playing, so Stop and application termination can
/// synchronously checkpoint even if SwiftUI hasn't dismissed the view yet.
@Observable final class JadePlaySession {
    var project: JadeWorld
    var home: JadeQuestMaps?
    var visitors: [String: JadeResident] = [:]
    var tour: JadeWorld?
    var encounters: JadeEncounters
    var bag: JadeBag
    var player: JadeWalker
    let clock: JadeClock

    init(world: JadeWorld, start: JadeMap, clock: JadeClock? = nil,
         save: JadeCheckpoint? = nil, now: TimeInterval = Date.timeIntervalSinceReferenceDate) {
        project = world
        self.clock = save.map { JadeClock(minutes: $0.minutes) } ?? clock ?? JadeClock(start: start.time)
        bag = save?.bag ?? JadeBag(world: world, now: now)
        encounters = save?.encounters ?? JadeEncounters()
        player = JadeWalker(in: start)
        if let ids = world.questLocations, let legacy = save?.home {
            bag.migratePickups(from: legacy.yard, locations: ids)
        }
        if let picked = bag.pickedUp {
            for i in project.maps.indices {
                project.maps[i].objects.removeAll { picked.contains($0.id) && $0.material != nil }
            }
        }
        guard let save else { return }

        let village = world.map(world.start) ?? start
        if world.questLocations == nil, var maps = save.home {
            for i in maps.yard.gates.indices where maps.yard.gates[i].destination != maps.cottage.id {
                maps.yard.gates[i].destination = village.id
                maps.yard.gates[i].arrival = village.spawn
            }
            home = maps
            project.maps += [maps.cottage, maps.yard]
        }
        if let maps = JadeQuestMaps(world: project) ?? home {
            for (name, id) in save.guests {
                guard let index = JadeQuest.people.firstIndex(of: name) else { continue }
                var guest = world.characters.first { $0.id == id } ?? JadeCharacter.questGuest(name)
                guard guest.questName == name, guest.shift(self.clock.period) == nil else { continue }
                guest.id = id
                visitors[name] = JadeResident(character: guest, cell: maps.visitorCells[index])
            }
        }
        if var room = save.rentalRoom, room.id == save.player.mapID {
            for i in room.gates.indices {
                let gate = room.gates[i]
                let destination = project.map(gate.destination) ?? village
                room.gates[i].destination = destination.id
                if destination.id != gate.destination || !destination.standable(gate.arrival.centre) {
                    room.gates[i].arrival = destination.spawn
                }
            }
            var preview = project
            preview.maps.append(room)
            tour = preview
        }
        bag.resumeFields(in: project, savedAt: save.savedAt, now: now)
        let target = (tour ?? project).map(save.player.mapID) ?? start
        let residents = target.id == home?.yard.id ? Array(visitors.values) : project.residents(in: target, time: self.clock.period)
        player = Self.landing(save.player, in: target, residents: residents) ?? JadeWalker(in: start)
    }

    // Old published worlds can still use the built-in layout. Never install
    // a second trail or override a connection edited in Studio.
    func connectCottage(art: JadeArt) {
        if project.questLocations != nil {
            guard home == nil, var maps = JadeQuestMaps(world: project) else { return }
            if bag.quest.furnished { maps.furnish(new: bag.quest.plan == .new, art: art) }
            if bag.quest.complete { maps.decorate(art: art) }
            if let index = project.maps.firstIndex(where: { $0.id == maps.cottage.id }) {
                project.maps[index] = maps.cottage
            }
            home = maps
            addVisitors(maps)
            return
        }
        guard let index = project.maps.firstIndex(where: { $0.id == project.start }),
              project.maps[index].interior == nil else { return }
        var village = project.maps[index]
        if let home, village.gates.contains(where: { $0.destination == home.yard.id }) { return }
        guard let (exit, landing) = village.cottageTrail() else { return }
        var maps = home ?? JadeQuestMaps(art: art)
        if maps.cottage.interior?.wall == "a_inside_cream_worn" {
            // Upgrade pre-trail checkpoints without losing crops, pickups or IDs.
            var room = JadeQuestMaps(art: art).cottage
            room.id = maps.cottage.id
            room.gates[0].destination = maps.yard.id
            maps.cottage = room
            for i in maps.yard.gates.indices where maps.yard.gates[i].destination == room.id {
                maps.yard.gates[i].arrival = room.spawn
            }
            for i in maps.yard.objects.indices where maps.yard.objects[i].material == "木棍" {
                maps.yard.objects[i].asset = "n_stick"
                maps.yard.objects[i].layer = .ground
            }
            if bag.quest.furnished { maps.furnish(new: bag.quest.plan == .new, art: art) }
            if bag.quest.complete { maps.decorate(art: art) }
            if player.mapID == room.id { player = JadeWalker(in: room) }
        }
        village.gates.append(JadeGate(cell: exit, destination: maps.yard.id, arrival: JadeCell(9, 12)))
        if let asset = art.entries["s_cottage_trail"] {
            var sign = JadeObject(asset, at: exit.base)
            sign.interaction = "小屋 · Cottage"
            village.objects.append(sign)
        }
        maps.yard.gates.removeAll { $0.destination != maps.cottage.id }
        maps.yard.gates.append(JadeGate(cell: JadeCell(9, 13), destination: village.id, arrival: landing))
        project.maps[index] = village
        project.maps.removeAll { $0.id == maps.cottage.id || $0.id == maps.yard.id }
        project.maps += [maps.cottage, maps.yard]
        home = maps
        addVisitors(maps)
    }

    private func addVisitors(_ maps: JadeQuestMaps) {
        for (i, name) in JadeQuest.people.enumerated() where visitors[name] == nil {
            guard !project.characters.contains(where: { $0.questName == name && !$0.schedule.isEmpty }) else { continue }
            let person = project.characters.first { $0.questName == name } ?? JadeCharacter.questGuest(name)
            visitors[name] = JadeResident(character: person, cell: maps.visitorCells[i])
        }
    }

    private static func landing(_ saved: JadeWalker, in map: JadeMap, residents: [JadeResident]) -> JadeWalker? {
        func clear(_ point: CGPoint) -> Bool {
            map.standable(point) && !residents.contains { hypot($0.point.x-point.x, $0.point.y-point.y) < 12 }
        }
        let same = map.id == saved.mapID
        let origin = same ? saved.point : map.spawn.centre
        if same && clear(origin) {
            var walker = saved
            walker.walking = false
            return walker
        }
        var walker = JadeWalker(in: map)
        if !same && clear(walker.point) { return walker }
        var nearest = CGFloat.infinity
        for y in 0..<map.rows {
            for x in 0..<map.columns {
                let point = JadeCell(x,y).centre
                let distance = hypot(point.x-origin.x, point.y-origin.y)
                guard distance < nearest, clear(point),
                      !map.gates.contains(where: { $0.rect.contains(point) }) else { continue }
                walker.point = point
                nearest = distance
            }
        }
        return nearest.isFinite ? walker : nil
    }

    func checkpoint(now: TimeInterval = Date.timeIntervalSinceReferenceDate) -> JadeCheckpoint {
        JadeCheckpoint(version: 1, savedAt: now, minutes: clock.minutes, player: player,
                       encounters: encounters, bag: bag, home: project.questLocations == nil ? home : nil, guests: visitors.mapValues(\.id),
                       rentalRoom: project.map(player.mapID) == nil ? tour?.map(player.mapID) : nil)
    }
}
