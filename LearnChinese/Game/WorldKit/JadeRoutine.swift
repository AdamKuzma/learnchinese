import CoreGraphics
import Foundation

/// A shift is an appointment, not a teleport. Only the play session owns
/// these positions; the editor and the saved world keep the appointments.
struct JadeRoutine {
    private struct Stop: Hashable {
        let map: UUID
        let cell: JadeCell
        init(_ map: UUID, _ cell: JadeCell) { self.map = map; self.cell = cell }
        init(_ shift: JadeShift) { self.init(shift.mapID, shift.cell) }
    }

    private struct Trip {
        var resident: JadeResident
        var map: UUID
        var lastReached: Stop
        var route: ArraySlice<Stop> = []
        var distance: CGFloat = 0
        var leaving = false
        var blockedFor: Double = 0
        var position: Stop { Stop(map, resident.cell) }

        init(_ npc: JadeCharacter, at stop: Stop) {
            resident = JadeResident(character: npc, cell: stop.cell)
            map = stop.map
            lastReached = stop
        }

        mutating func follow(_ path: [Stop]) {
            route = path[...]
            if route.first == position && resident.point == position.cell.centre { route = route.dropFirst() }
            resident.frame = -1
            blockedFor = 0
        }
    }

    private var people: [UUID: Trip] = [:]
    private(set) var period: JadeTime

    init(_ world: JadeWorld, at time: JadeTime) {
        period = time
        for npc in world.characters {
            if let shift = npc.shift(time) { people[npc.id] = Trip(npc, at: Stop(shift)) }
        }
    }

    func residents(in mapID: UUID) -> [JadeResident] {
        people.values.compactMap { $0.map == mapID ? $0.resident : nil }
    }

    /// Preview the authored walk, without temporary player or crowd detours.
    static func preview(from start: JadeShift, to end: JadeShift, in world: JadeWorld) -> [JadeCell]? {
        var paths = Paths(world)
        return paths.find(from: Stop(start), to: Stop(end), avoiding: [])?
            .filter { $0.map == end.mapID }.map(\.cell)
    }

    mutating func change(to time: JadeTime, in world: JadeWorld) {
        guard time != period else { return }
        period = time
        let stationary = Set(people.values.compactMap { trip -> Stop? in
            guard let shift = trip.resident.character.shift(time), Stop(shift) == trip.position else { return nil }
            return trip.position
        })
        var paths = Paths(world)
        for npc in world.characters {
            let target = npc.shift(time).map(Stop.init)
            if var trip = people[npc.id] {
                trip.leaving = target == nil
                // Finish the partial tile before turning if the editor jumps
                // to another period while a resident is already walking.
                let start = trip.position
                let path = paths.find(from: start, to: target, avoiding: stationary)
                trip.follow(path ?? [start])
                people[npc.id] = trip
                paths.traffic.formUnion(trip.route)
            } else if let target {
                // A previously off-duty villager enters from a door or the
                // map boundary, walking the local approach in reverse.
                let approach = paths.find(from: target, to: nil, avoiding: stationary) ?? [target]
                var trip = Trip(npc, at: approach.last ?? target)
                trip.follow(Array(approach.reversed()))
                people[npc.id] = trip
                paths.traffic.formUnion(trip.route)
            }
        }
    }

    mutating func advance(in world: JadeWorld, seconds: Double, player: JadeWalker, talkingTo: UUID? = nil) {
        let dt = min(0.05, max(seconds, 0))
        guard dt > 0 else { return }
        for npc in world.characters {
            guard var trip = people[npc.id] else { continue }
            if npc.id == talkingTo {
                trip.resident.frame = -1
                let dx = player.point.x - trip.resident.point.x
                let dy = player.point.y - trip.resident.point.y
                trip.resident.facing = abs(dx) > abs(dy) ? (dx > 0 ? "right" : "left") : (dy > 0 ? "down" : "up")
                if people[npc.id]?.resident.facing != trip.resident.facing || people[npc.id]?.resident.frame != -1 {
                    people[npc.id] = trip
                }
                continue
            }
            if trip.route.isEmpty && !trip.leaving {
                if trip.resident.facing != "down" { people[npc.id]?.resident.facing = "down" }
                continue
            }
            var budget = CGFloat(dt) * 26
            while let stop = trip.route.first, budget > 0 {
                let old = trip.resident.point
                let end = stop.cell.centre
                let dx = end.x-old.x, dy = end.y-old.y
                let length = hypot(dx,dy)
                let transfer = stop.map != trip.map || length > CGFloat(jadeUnit)
                let step = min(length, budget)
                let next = transfer || length <= budget ? end :
                    CGPoint(x: old.x + dx*step/length, y: old.y + dy*step/length)
                func obstructs(_ feet: CGPoint) -> Bool {
                    let d = hypot(next.x-feet.x, next.y-feet.y)
                    return d < 12 && (transfer || d < hypot(old.x-feet.x, old.y-feet.y))
                }
                let playerBlocks = player.mapID == stop.map && obstructs(player.point)
                let blocker = people.values.first {
                    $0.resident.id != npc.id && $0.map == stop.map && obstructs($0.resident.point)
                }
                // Two people can reach opposite ends of a one-tile doorway
                // together. Complete both crossings before checking the next step.
                if transfer, !playerBlocks, var other = blocker, other.resident.id != talkingTo,
                   other.resident.point == end, other.route.first == trip.position,
                   old == trip.position.cell.centre, trip.map != stop.map,
                   player.mapID != trip.map || hypot(player.point.x-old.x, player.point.y-old.y) >= 12 {
                    other.map = trip.map
                    other.resident.point = old
                    other.lastReached = trip.position
                    other.route = other.route.dropFirst()
                    other.blockedFor = 0
                    people[other.resident.id] = other
                } else if playerBlocks || blocker != nil {
                    trip.resident.frame = -1
                    trip.blockedFor += dt
                    if trip.blockedFor >= 0.75 {
                        trip.blockedFor = 0
                        let others = people.values.filter { $0.resident.id != npc.id }.map(\.position)
                        var obstacles = Set(others)
                        obstacles.insert(Stop(player.mapID, JadeCell(at: player.point)))
                        var paths = Paths(world)
                        // Two walkers can be approaching the same tile center
                        // from opposite sides. Back out to the last clear
                        // waypoint before routing around the occupied tile.
                        if let detour = paths.find(from: trip.lastReached, to: npc.shift(period).map(Stop.init),
                                                   avoiding: obstacles) {
                            trip.follow(detour)
                        }
                    }
                    break
                }
                trip.blockedFor = 0
                if !transfer && length > 0 {
                    trip.resident.facing = abs(dx) > abs(dy) ? (dx > 0 ? "right" : "left") : (dy > 0 ? "down" : "up")
                    trip.distance += step
                    trip.resident.frame = Int(trip.distance / 6) % 4
                    budget -= step
                }
                trip.map = stop.map
                trip.resident.point = next
                if next == end {
                    trip.lastReached = stop
                    trip.route = trip.route.dropFirst()
                }
            }
            if trip.route.isEmpty {
                trip.resident.frame = -1
                trip.resident.facing = "down"
            }
            people[npc.id] = trip.leaving && trip.route.isEmpty ? nil : trip
        }
    }

    /// Weighted shortest path across directed gates. Each edge retains the
    /// exact entrance tile so wide gates land in the corresponding lane.
    private struct Paths {
        let maps: [UUID: JadeMap]
        private struct Edge {
            let destination: Stop
            let entrance: Stop?
            let cost: Int
        }
        private var neighbors: [Stop: [Edge]] = [:]
        var traffic = Set<Stop>()

        init(_ world: JadeWorld) {
            maps = Dictionary(uniqueKeysWithValues: world.maps.map { ($0.id, $0) })
        }

        private mutating func edges(_ node: Stop) -> [Edge] {
            if let cached = neighbors[node] { return cached }
            guard let map = maps[node.map] else { return [] }
            var result: [Edge] = []
            for (dx,dy) in [(1,0),(0,1),(-1,0),(0,-1)] {
                let cell = JadeCell(node.cell.x+dx,node.cell.y+dy)
                guard map.canWalk(from: node.cell, to: cell) else { continue }
                let next = Stop(node.map, cell)
                if let gate = map.gates.first(where: { $0.rect.contains(cell.centre) }) {
                    let landing = gate.landing(from: cell)
                    guard maps[gate.destination]?.standable(landing.centre) == true else { continue }
                    result.append(Edge(destination: Stop(gate.destination,landing), entrance: next, cost: 4))
                } else {
                    let cost: Int
                    switch map[cell].surface {
                    case "path", "stone", "brick", "flag", "gravel", "dirt", "stepping": cost = 2
                    case "soil": cost = 8
                    default: cost = map.interior == nil && !map[cell].surface.contains("_bridge") ? 3 : 2
                    }
                    result.append(Edge(destination: next, entrance: nil, cost: cost))
                }
            }
            neighbors[node] = result
            return result
        }

        mutating func find(from start: Stop, to goal: Stop?, avoiding obstacles: Set<Stop>) -> [Stop]? {
            guard let origin = maps[start.map], origin.contains(start.cell) else { return nil }
            if let goal, start != goal, obstacles.contains(goal) { return nil }
            // Integer travel costs allow a bucket queue with no full-list sort.
            var pending = [0: [start]], costs = [start: 0], cost = 0
            var previous: [Stop: (Stop, Stop?)] = [:]
            func path(to end: Stop) -> [Stop] {
                var route = [end], cursor = end
                while let (prior, entrance) = previous[cursor] {
                    if let entrance { route.append(entrance) }
                    route.append(prior)
                    cursor = prior
                }
                return route.reversed()
            }
            var fallback: Stop?
            while !pending.isEmpty {
                guard let nodes = pending.removeValue(forKey: cost) else { cost += 1; continue }
                for node in nodes where costs[node] == cost {
                    if node == goal { return path(to: node) }
                    if goal == nil {
                        let c = node.cell
                        if origin.gates.contains(where: { $0.rect.contains(c.centre) }) { return path(to: node) }
                        if node != start && (c.x == 0 || c.y == 0 || c.x == origin.columns-1 || c.y == origin.rows-1) {
                            if origin.gates.isEmpty { return path(to: node) }
                            if fallback == nil { fallback = node }
                        }
                    }
                    for edge in edges(node) {
                        if goal == nil, let entrance = edge.entrance {
                            if !obstacles.contains(entrance) { return path(to: node) + [entrance] }
                            continue
                        }
                        let next = edge.destination
                        if obstacles.contains(next) || edge.entrance.map(obstacles.contains) == true { continue }
                        // Prefer the other lane of a road when people commute
                        // in opposite directions, but allow shared doorways.
                        let total = cost + edge.cost + (traffic.contains(next) ? 2 : 0)
                        guard total < costs[next, default: Int.max] else { continue }
                        costs[next] = total
                        previous[next] = (node, edge.entrance)
                        pending[total, default: []].append(next)
                    }
                }
                cost += 1
            }
            if goal == nil {
                if let fallback { return path(to: fallback) }
                let spawn = Stop(start.map, origin.spawn)
                if costs[spawn] != nil { return path(to: spawn) }
            }
            return nil
        }
    }
}
