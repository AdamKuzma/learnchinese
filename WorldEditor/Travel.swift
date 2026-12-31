import Foundation

extension JadeGate {
    func canMatch(in target: JadeMap) -> Bool {
        columns <= target.columns && rows <= target.rows
    }

    func clamped(_ anchor: JadeCell, in target: JadeMap) -> JadeCell {
        JadeCell(max(0, min(anchor.x, target.columns - arrivalColumns)),
                 max(0, min(anchor.y, target.rows - arrivalRows)))
    }

    /// Edge roads keep their row/column even if the maps have different
    /// dimensions. Prefer the thin edge of a strip at a corner.
    func oppositeEdge(from source: JadeMap, to target: JadeMap) -> JadeCell? {
        let left = cell.x == 0, right = cell.x + columns == source.columns
        let top = cell.y == 0, bottom = cell.y + rows == source.rows
        if (left || right) && (rows >= columns || !(top || bottom)) {
            return clamped(JadeCell(left ? target.columns - arrivalColumns : 0, cell.y), in: target)
        } else if top || bottom {
            return clamped(JadeCell(cell.x, top ? target.rows - arrivalRows : 0), in: target)
        }
        return nil
    }

    mutating func aim(from source: JadeMap, to target: JadeMap) {
        destination = target.id
        if returnID == nil && !canMatch(in: target) { matchTiles = nil }
        arrival = oppositeEdge(from: source, to: target) ?? clamped(target.spawn, in: target)
    }
}

private extension JadeWorld {
    /// Edit both endpoints in one world snapshot. Look up the return by ID
    /// after replacing the source, since both can be on the same map.
    mutating func replace(_ gate: JadeGate, on source: UUID, with replacements: [JadeGate]) {
        guard let i = maps.firstIndex(where: { $0.id == source }),
              let j = maps[i].gates.firstIndex(where: { $0.id == gate.id }) else { return }
        maps[i].gates.replaceSubrange(j...j, with: replacements)
        if let back = gate.returnID, let old = maps.firstIndex(where: { $0.id == gate.destination }) {
            maps[old].gates.removeAll { $0.id == back }
        }
        for item in replacements {
            if let back = item.reverse(from: source), let target = maps.firstIndex(where: { $0.id == item.destination }) {
                maps[target].gates.append(back)
            }
        }
    }
}

extension Studio {
    func selectGate(_ id: UUID) {
        clearSelection()
        tool = .select
        layer = .travel
        selectedGate = id
        showTravel = true
        surface?.focus()
    }

    func connect(from first: JadeCell, to last: JadeCell) {
        guard canEdit(.travel), map.contains(first), map.contains(last) else { return }
        let other = world.maps.first { $0.id != active } ?? map
        var gate = JadeGate(cell: JadeCell(min(first.x, last.x), min(first.y, last.y)),
                            columns: abs(first.x - last.x) + 1, rows: abs(first.y - last.y) + 1,
                            destination: other.id, arrival: other.spawn)
        if let existing = map.gates.first(where: { $0.rect.intersects(gate.rect) }) {
            selectGate(existing.id)
            if first != last { error = "Travel zones can't overlap. Select the existing zone to edit it." }
            return
        }
        if first != last { gate.matchTiles = true }
        gate.aim(from: map, to: other)
        edit { $0.gates.append(gate) }
        selectGate(gate.id)
    }

    func editGate(_ body: (inout JadeGate) -> Void) {
        guard canEdit(.travel), let old = gate else { return }
        var next = old
        body(&next)
        guard let target = world.map(next.destination) else { return }
        next.arrival = next.clamped(next.arrival, in: target)
        guard next.fits(in: target) else {
            error = "The \(next.columns) × \(next.rows) connection won't fit on \(target.name). Choose a smaller entrance or a single arrival."
            return
        }
        guard old != next else { return }
        let source = active
        if let back = next.reverse(from: source) {
            let overlap = target.gates.contains { other in
                if target.id == old.destination && other.id == old.returnID { return false }
                return other.rect.intersects(back.rect)
            }
            guard !overlap else {
                error = "The return zone overlaps another entrance on \(target.name). Pick a free area or switch to one-way first."
                return
            }
        }
        change { $0.replace(old, on: source, with: [next]) }
    }

    func setTwoWay(_ enabled: Bool) {
        editGate { link in
            if enabled {
                link.returnID = link.returnID ?? UUID()
                if link.columns * link.rows > 1 { link.matchTiles = true }
            } else {
                link.returnID = nil
            }
        }
    }

    func removeGate(_ gate: JadeGate) {
        guard canEdit(.travel) else { return }
        let source = active
        change { $0.replace(gate, on: source, with: []) }
        if selectedGate == gate.id { clearSelection() }
    }

    /// Keep each existing route when a road needs individually placed lanes.
    func splitGate() {
        guard canEdit(.travel), let gate, (2...64).contains(gate.columns * gate.rows) else { return }
        var links: [JadeGate] = []
        for y in 0..<gate.rows {
            for x in 0..<gate.columns {
                let cell = JadeCell(gate.cell.x + x, gate.cell.y + y)
                links.append(JadeGate(cell: cell, destination: gate.destination, arrival: gate.landing(from: cell),
                                      returnID: gate.returnID == nil ? nil : UUID()))
            }
        }
        let source = active
        change { $0.replace(gate, on: source, with: links) }
        selectGate(links[0].id)
    }
}
