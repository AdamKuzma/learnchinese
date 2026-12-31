import CoreGraphics
import Foundation

private let footRadius: CGFloat = 5

extension JadeTile {
    var impassable: Bool {
        surface == JadeInterior.outside || (blocked ?? ["water", "deep_water", "cliff"].contains(surface))
    }
    var ramp: Bool { ["stairs", "slope", "wood_stairs"].contains(surface) }
}

extension JadeMap {
    // The same two-foot stance and independent X/Y sliding as VillageScene.
    func standable(_ point: CGPoint, from start: CGPoint? = nil) -> Bool {
        guard terrainAllows(point, from: start) else { return false }
        return clearFeet(from: point, to: point)
    }

    /// Adjacent tile centers can both be clear with a narrow object or a
    /// cliff lip in between. Check both sides of the seam and sweep the feet.
    func canWalk(from a: JadeCell, to b: JadeCell) -> Bool {
        let p = a.centre, q = b.centre
        let seam = CGPoint(x: (p.x + q.x)/2, y: (p.y + q.y)/2)
        let before = CGPoint(x: seam.x - CGFloat(b.x-a.x)*0.5, y: seam.y - CGFloat(b.y-a.y)*0.5)
        let after = CGPoint(x: seam.x + CGFloat(b.x-a.x)*0.5, y: seam.y + CGFloat(b.y-a.y)*0.5)
        return contains(b) && terrainAllows(q, from: p) && terrainAllows(before, from: p)
            && terrainAllows(after, from: p) && clearFeet(from: p, to: q)
    }

    private func terrainAllows(_ point: CGPoint, from start: CGPoint?) -> Bool {
        let cell = JadeCell(at: point)
        guard contains(cell) else { return false }
        if interior != nil && !roomFloor(cell).contains(point) { return false }
        if let start {
            let last = JadeCell(at: start)
            guard contains(last) else { return false }
            let a = self[last], b = self[cell]
            if a.height != b.height && (abs(a.height - b.height) > 1 || !(a.ramp || b.ramp)) { return false }
        }
        if self[cell].blocked == nil {
            let y = point.y - cell.rect.minY
            if y < CGFloat(JadeRelief.faceAbove(cell, in: self)) ||
                y >= CGFloat(jadeUnit - JadeRelief.lipBelow(cell, in: self)) { return false }
        }
        for dx in [-footRadius, 0, footRadius] {
            let foot = CGPoint(x: point.x + dx, y: point.y)
            let step = JadeCell(at: foot)
            if !contains(step) || self[step].impassable { return false }
            if interior != nil && step != cell && (hasPartition(step) || wallBase(at: step) != nil) { return false }
        }
        return true
    }

    private func clearFeet(from a: CGPoint, to b: CGPoint) -> Bool {
        let feet = CGRect(x: min(a.x,b.x)-footRadius, y: min(a.y,b.y)-0.25,
                          width: abs(a.x-b.x)+2*footRadius, height: abs(a.y-b.y)+0.5)
        return !objects.contains { !$0.block.isEmpty && $0.footprint.intersects(feet) }
    }
}

extension JadeGate {
    /// The inspector and publication check the same feet and obstacles as the
    /// walker. Old single-destination doors only need one accessible entrance.
    func obstruction(from source: JadeMap, to target: JadeMap) -> String? {
        for y in 0..<rows {
            for x in 0..<columns {
                let entry = JadeCell(cell.x + x, cell.y + y)
                if !source.standable(entry.centre) {
                    if matchesTiles { return "Entrance blocked at \(entry.x), \(entry.y)." }
                    continue
                }
                let exit = landing(from: entry)
                if !target.standable(exit.centre) {
                    return "Arrival blocked at \(exit.x), \(exit.y)."
                }
                if !matchesTiles { return nil }
            }
        }
        return matchesTiles ? nil : "Entrance blocked."
    }
}

struct JadeWalker: Codable {
    var mapID: UUID
    var point: CGPoint
    var facing = "down"
    var right = false
    var walking = false
    private var suppressedGate: UUID?
    private var arrivalDirection = CGPoint.zero

    init(in map: JadeMap) {
        mapID = map.id
        point = map.spawn.centre
        suppressedGate = map.gates.first { $0.rect.contains(map.spawn.centre) }?.id
    }

    func nearby(in map: JadeMap) -> JadeObject? {
        func distance(_ object: JadeObject) -> CGFloat { hypot(point.x - object.target.x, point.y - object.target.y) }
        return map.objects.filter { !$0.interaction.isEmpty && distance($0) < 32 }.min { distance($0) < distance($1) }
    }

    func nearbyCharacter(in world: JadeWorld, time: JadeTime? = nil, residents: [JadeResident]? = nil) -> JadeCharacter? {
        guard let map = world.map(mapID) else { return nil }
        let here = JadeCell(at: point)
        guard map.contains(here) else { return nil }
        func distance(_ npc: JadeResident) -> CGFloat { hypot(point.x - npc.point.x, point.y - npc.point.y) }
        return (residents ?? world.residents(in: map, time: time ?? map.time))
            .filter { distance($0) <= 36 && map[$0.cell].height == map[here].height }
            .min { distance($0) < distance($1) }?.character
    }

    /// Returns true only when a gate actually transfers the walker.
    @discardableResult
    mutating func step(in world: JadeWorld, direction: CGPoint, seconds: Double, time: JadeTime? = nil,
                       residents: [JadeResident]? = nil) -> Bool {
        let strength = hypot(direction.x, direction.y)
        walking = strength > 0.12
        guard walking, let map = world.map(mapID) else { return false }
        if abs(direction.x) > abs(direction.y) {
            facing = "side"
        } else {
            facing = direction.y > 0 ? "down" : "up"
        }
        right = facing == "side" && direction.x > 0
        let distance = 78 * min(0.05, max(0, seconds)) * min(1, strength)
        // Sub-pixel steps also catch very thin authored collision rectangles.
        let n = max(1, Int(ceil(distance)))
        let step = distance / strength / Double(n)
        let people = residents ?? world.residents(in: map, time: time ?? map.time)
        func clear(_ candidate: CGPoint, from current: CGPoint) -> Bool {
            guard map.standable(candidate, from: current) else { return false }
            return people.allSatisfy { resident in
                let feet = resident.point
                let next = hypot(candidate.x-feet.x, candidate.y-feet.y)
                // A time change can place a resident on top of the player.
                return next >= 12 || next >= hypot(current.x-feet.x, current.y-feet.y)
            }
        }
        for _ in 0..<n {
            let x = CGPoint(x: point.x + direction.x * step, y: point.y)
            if clear(x, from: point) { point = x }
            let y = CGPoint(x: point.x, y: point.y + direction.y * step)
            if clear(y, from: point) { point = y }
            guard let gate = map.gates.first(where: { $0.rect.contains(point) }) else {
                suppressedGate = nil
                continue
            }
            if suppressedGate == gate.id {
                // A paired landing is also an exit. Holding the original
                // direction must not bounce, but turning straight back out
                // at the map boundary works without an extra step inland.
                let backX = direction.x * arrivalDirection.x < 0 &&
                    (x.x < footRadius || x.x + footRadius >= map.bounds.maxX)
                let backY = direction.y * arrivalDirection.y < 0 &&
                    (y.y < 0 || y.y >= map.bounds.maxY)
                guard gate.returnID != nil, backX || backY else { continue }
            }
            let landing = gate.landing(from: JadeCell(at: point))
            guard let destination = world.map(gate.destination),
                  destination.standable(landing.centre) else { continue }
            point = landing.centre
            mapID = destination.id
            suppressedGate = destination.gates.first { $0.rect.contains(point) }?.id
            arrivalDirection = direction
            return true
        }
        return false
    }
}

/// Match the story game's curtain. Retain the entire landing state so lane
/// selection, facing and return-gate suppression survive the camera cut.
enum JadeTravelFade {
    case idle
    case leaving(JadeWalker, elapsed: Double)
    case entering(elapsed: Double)

    private static let out = 0.20, hold = 0.08, reveal = 0.24

    var active: Bool {
        if case .idle = self { return false }
        return true
    }

    var opacity: Double {
        let t: Double
        switch self {
        case .idle: return 0
        case .leaving(_, let elapsed): t = elapsed / Self.out
        case .entering(let elapsed): t = 1 - max(0, elapsed - Self.hold) / Self.reveal
        }
        return t * t * (3 - 2 * t)
    }

    mutating func update(_ player: inout JadeWalker, in world: JadeWorld, direction: CGPoint,
                         seconds: Double, time: JadeTime, residents: [JadeResident]? = nil) {
        let dt = max(0, min(seconds, 0.05))
        switch self {
        case .idle:
            var next = player
            if next.step(in: world, direction: direction, seconds: dt, time: time, residents: residents) {
                next.walking = false
                player.walking = false
                self = .leaving(next, elapsed: 0)
            } else {
                player = next
            }
        case .leaving(let landing, let elapsed):
            if elapsed + dt >= Self.out {
                player = landing
                self = .entering(elapsed: 0)
            } else {
                self = .leaving(landing, elapsed: elapsed + dt)
            }
        case .entering(let elapsed):
            self = elapsed + dt >= Self.hold + Self.reveal ? .idle : .entering(elapsed: elapsed + dt)
        }
    }
}

struct JadeCamera {
    var scale: CGFloat
    var origin: CGPoint

    init(view: CGSize, map: JadeMap, point: CGPoint, touch: Bool = false) {
        // Use the extra portrait height for terrain below the player. Only
        // tighten the framing if a smaller map would leave empty margins.
        let height = touch && view.height > view.width ? CGFloat(22 * jadeUnit) : 360
        let fill = touch ? max(view.width / map.bounds.width, view.height / map.bounds.height) : 0
        let zoom = min(3.4, max(1.15, view.width / 640, view.height / height, fill))
        scale = zoom
        func offset(_ length: CGFloat, _ span: CGFloat, _ focus: CGFloat) -> CGFloat {
            let slack = length - span * zoom
            return slack >= 0 ? slack / 2 : min(0, max(slack, length / 2 - focus * zoom))
        }
        origin = CGPoint(x: offset(view.width, map.bounds.width, point.x),
                         y: offset(view.height, map.bounds.height, point.y - 18))
    }
}
