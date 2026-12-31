import Foundation
import CoreGraphics

struct JadeInterior: Codable, Equatable {
    enum Timber: String, CaseIterable, Codable {
        case elm, cedar, walnut, red
        var name: String { self == .red ? "Red lacquer" : rawValue.capitalized }
    }
    static let outside = "room_void"
    var wall = "a_inside_cream"
    var timber: Timber = .elm
    var ambientLight: Double?
    var ambient: Double {
        get { ambientLight ?? 0 }
        set { ambientLight = newValue == 0 ? nil : newValue }
    }
}

extension JadeAsset {
    var isRoomWall: Bool {
        // Include facade panels and paper/silk partitions but not lintels,
        // pillars, window overlays or similarly sized outdoor fences.
        (category == "Walls" || category == "Interior walls" || category == "Damaged walls") &&
            join && block.height > 0 && width == jadeUnit && height == 2 * jadeUnit
    }

    var mountsOnWall: Bool {
        isRoomWall || id.hasPrefix("room_window_") || id.hasPrefix("room_hanging_") ||
            id.hasPrefix("a_inside_view_") || id.hasPrefix("a_inside_round_") || id == "a_inside_window"
    }
}

extension JadeMap {
    func hasPartition(_ c: JadeCell) -> Bool {
        interior != nil && contains(c) && self[c].partition == true && !opening(c)
    }

    func insideRoom(_ c: JadeCell) -> Bool {
        contains(c) && (self[c].surface != JadeInterior.outside || hasPartition(c))
    }

    private func opening(_ cell: JadeCell) -> Bool {
        gates.contains { $0.rect.contains(cell.centre) }
    }

    /// A hand-drawn run has a single structural cell per segment. Its face
    /// is inferred again when the adjacent floor or another segment changes.
    enum WallProfile { case face, post, sill }

    func partitionProfile(_ c: JadeCell) -> WallProfile? {
        guard hasPartition(c) else { return nil }
        let up = JadeCell(c.x, c.y-1), down = JadeCell(c.x, c.y+1)
        let left = JadeCell(c.x-1, c.y), right = JadeCell(c.x+1, c.y)
        let across = hasPartition(left) || hasPartition(right)
        if !across && (hasPartition(up) || hasPartition(down)) { return .post }
        // Erasing a doorway can leave a single segment at the end of a run.
        // Keep that stub vertical without filling in the intervening floor.
        if !across && [-2, 2, -3, 3].contains(where: { dy in
            let other = JadeCell(c.x, c.y+dy)
            return hasPartition(other) && !hasPartition(JadeCell(c.x-1, other.y))
                && !hasPartition(JadeCell(c.x+1, other.y))
                && (abs(dy) == 2 || hasPartition(JadeCell(c.x, other.y+dy.signum())))
        }) { return .post }
        if hasPartition(up) && hasPartition(down) && (!insideRoom(left) || !insideRoom(right)) { return .post }
        if !insideRoom(down) && insideRoom(up) {
            // An L drawn on empty canvas has a post above its elbow, not
            // a floor. Follow the adjoining panel until there is a room.
            if hasPartition(up) && [left, right].contains(where: {
                hasPartition($0) && !insideRoom(JadeCell($0.x, $0.y-1))
            }) { return .face }
            return .sill
        }
        if !across && insideRoom(up) && insideRoom(down) && (!insideRoom(left) || !insideRoom(right)) {
            return .post
        }
        return .face
    }

    /// A raised panel projects over the tile above it. Picking the artwork
    /// must not turn that upper tile into a second collision or divider.
    func panelAnchor(at cell: JadeCell) -> JadeCell? {
        guard contains(cell), interior != nil else { return nil }
        let below = JadeCell(cell.x, cell.y+1)
        if partitionProfile(below) == .face && !hasPartition(cell) { return below }
        return wallBase(at: cell)
    }

    /// Automatic walls use the first two rows of a floor run, never a
    /// narrow passage or entrance. A painted partition owns only its base.
    func wallBase(at c: JadeCell) -> JadeCell? {
        guard interior != nil, insideRoom(c) else { return nil }
        if let profile = partitionProfile(c) { return profile == .face ? c : nil }
        let above = JadeCell(c.x, c.y-1)
        let base = insideRoom(above) ? c : JadeCell(c.x, c.y+1)
        guard !insideRoom(JadeCell(base.x, base.y-2)), insideRoom(base), !hasPartition(base),
              !hasPartition(JadeCell(base.x, base.y-1)),
              insideRoom(JadeCell(base.x, base.y+1)), !opening(base),
              !opening(JadeCell(base.x, base.y-1)) else { return nil }
        return base
    }

    /// Bits correspond to the four profiles in rooms.py. The trim sits
    /// inside the footprint, so it works equally well at the map edge.
    func roomEdges(_ cell: JadeCell) -> Int {
        guard interior != nil, insideRoom(cell), !hasPartition(cell), !opening(cell) else { return 0 }
        var mask = 0
        if !insideRoom(JadeCell(cell.x-1, cell.y)) { mask |= 1 }
        if !insideRoom(JadeCell(cell.x+1, cell.y)) { mask |= 2 }
        if !insideRoom(JadeCell(cell.x, cell.y-1)) { mask |= 4 }
        if !insideRoom(JadeCell(cell.x, cell.y+1)) { mask |= 8 }
        return mask
    }

    func postX(_ cell: JadeCell) -> CGFloat {
        let west = insideRoom(JadeCell(cell.x-1, cell.y))
        let east = insideRoom(JadeCell(cell.x+1, cell.y))
        if west == east { return cell.rect.minX + 8 }
        return cell.rect.minX + (west == (self[cell].surface != JadeInterior.outside) ? 16 : 0)
    }

    /// The same eight-pixel timber edge is used for placement and rendering.
    /// A cursor on a divider chooses the room on that side of the beam.
    func roomSpan(at point: CGPoint, within extent: CGRect? = nil) -> ClosedRange<CGFloat>? {
        let c = JadeCell(at: point)
        guard interior != nil, insideRoom(c) else { return nil }
        var left = c, right = c
        if partitionProfile(c) == .post {
            let x = postX(c)
            let west = JadeCell(c.x-1,c.y), east = JadeCell(c.x+1,c.y)
            if !insideRoom(east) || (insideRoom(west) && point.x < x+4) {
                left = west
            } else { right = east }
        }
        func edge(_ cell: JadeCell, _ step: Int) -> CGFloat {
            var tile = cell
            while insideRoom(tile) {
                if partitionProfile(tile) == .post { return postX(tile) + (step < 0 ? 8 : 0) }
                if let extent {
                    if step < 0 && tile.rect.minX+8 <= extent.minX { return tile.rect.minX+8 }
                    if step > 0 && tile.rect.maxX-8 >= extent.maxX { return tile.rect.maxX-8 }
                }
                let next = JadeCell(tile.x+step, tile.y)
                if !insideRoom(next) {
                    let pad: CGFloat = opening(tile) ? 0 : 8
                    return step < 0 ? tile.rect.minX + pad : tile.rect.maxX - pad
                }
                tile = next
            }
            return step < 0 ? tile.rect.maxX : tile.rect.minX
        }
        let lo = edge(left, -1), hi = edge(right, 1)
        return lo < hi ? lo...hi : nil
    }

    /// Constrain the whole sprite to its room, including at stepped cutouts.
    /// Painted front panels project into the row above their structural cell.
    func roomClips(_ rect: CGRect) -> [CGRect]? {
        guard interior != nil else { return nil }
        let extent = rect.insetBy(dx: -ceil(rect.height * 0.1), dy: 0)
        guard let lane = roomSpan(at: CGPoint(x: rect.midX, y: rect.maxY-1), within: extent) else { return nil }
        var clips = [CGRect]()
        let start = max(0, JadeCell(at: rect.origin).y)
        let end = min(rows, Int(ceil(rect.maxY / CGFloat(jadeUnit))))
        guard start < end else { return [] }
        for y in start..<end {
            let cell = JadeCell(at: CGPoint(x: rect.midX, y: CGFloat(y*jadeUnit)))
            let below = JadeCell(cell.x,y+1)
            let row = !insideRoom(cell) && partitionProfile(below) == .face ? below : cell
            guard let span = roomSpan(at: CGPoint(x: rect.midX, y: row.centre.y), within: extent) else { continue }
            let lo = max(span.lowerBound, lane.lowerBound), hi = min(span.upperBound, lane.upperBound)
            if hi > lo {
                clips.append(CGRect(x: lo, y: cell.rect.minY, width: hi-lo, height: cell.rect.height))
            }
        }
        return clips
    }

    func roomFloor(_ cell: JadeCell) -> CGRect {
        guard insideRoom(cell), !hasPartition(cell), wallBase(at: cell) == nil else { return .null }
        let edges = roomEdges(cell)
        var rect = cell.rect
        if edges & 1 != 0 { rect = rect.divided(atDistance: 8, from: .minXEdge).remainder }
        if edges & 2 != 0 { rect = rect.divided(atDistance: 8, from: .maxXEdge).remainder }
        if edges & 4 != 0 { rect = rect.divided(atDistance: 10, from: .minYEdge).remainder }
        if edges & 8 != 0 { rect = rect.divided(atDistance: 10, from: .maxYEdge).remainder }
        return rect
    }
}

/// Build one display list for the current footprint, not new world objects.
/// Wall finishes sit behind windows and furniture; cut edges cover the feet.
struct JadeRoomDrawing {
    private typealias Piece = (image: CGImage, rect: CGRect)
    private var walls: [Piece] = []
    private var trim: [Piece] = []
    private let tiles: [JadeTile]
    private let columns: Int
    private let gates: [JadeGate]
    private let style: JadeInterior

    func matches(_ map: JadeMap) -> Bool {
        columns == map.columns && style == map.interior && tiles == map.tiles && gates == map.gates
    }

    init(_ map: JadeMap, style: JadeInterior, art: JadeArt) {
        self.style = style
        tiles = map.tiles
        columns = map.columns
        gates = map.gates
        let rim = "room_rim_" + style.timber.rawValue
        // Flush cutaway beams against the floor at the perimeter. Within
        // the room the same timber runs through the centre of the divider.
        func postOffset(_ cell: JadeCell) -> CGFloat { map.postX(cell) - cell.rect.minX }
        // Stop a horizontal run at its uprights instead of letting the
        // 24px tile stick out past an 8px side beam.
        func span(_ cell: JadeCell, joining neighbour: JadeCell) -> CGRect {
            var rect = cell.rect
            if map.partitionProfile(neighbour) == .post {
                let offset = postOffset(neighbour)
                if !map.hasPartition(JadeCell(cell.x-1, cell.y)) && map.hasPartition(JadeCell(cell.x+1, cell.y)) {
                    rect = rect.divided(atDistance: offset, from: .minXEdge).remainder
                } else if !map.hasPartition(JadeCell(cell.x+1, cell.y)) && map.hasPartition(JadeCell(cell.x-1, cell.y)) {
                    rect.size.width = offset + 8
                }
            }
            return rect
        }
        let upright = art.image(rim, frame: 1)
        let cap = art.image(rim, frame: 4)
        let pin = art.image(rim)
        var joints = [Piece]()
        var ends = [Piece]()
        // Short spans keep their native pixel pitch, including the grain
        // and the finish at the edge of a panel.
        func piece(_ image: CGImage, _ rect: CGRect, alignRight: Bool = false) -> Piece {
            let width = CGFloat(image.width)
            let crop = CGRect(x: alignRight ? width-rect.width : 0, y: 0, width: rect.width, height: rect.height)
            if rect.width == width && rect.height == CGFloat(image.height) { return (image, rect) }
            return (image.cropping(to: crop) ?? image, rect)
        }
        let endFace = art.image("room_end_" + style.timber.rawValue)
        func finishEnd(x: CGFloat, top: CGFloat, bottom: CGFloat) {
            guard let endFace, bottom > top else { return }
            let height = min(CGFloat(endFace.height), bottom-top)
            let rect = CGRect(x: x, y: bottom-height, width: 8, height: height)
            // A one-cell stub still gets a foot, but never covers the opening.
            let crop = CGRect(x: 0, y: CGFloat(endFace.height)-height, width: 8, height: height)
            ends.append((endFace.cropping(to: crop) ?? endFace, rect))
        }
        func beam(x: CGFloat, top: CGFloat, bottom: CGFloat) {
            guard let upright, bottom > top else { return }
            var y = top
            while y < bottom {
                let h = min(24, bottom-y)
                joints.append(piece(upright, CGRect(x: x, y: y, width: 24, height: h)))
                y += h
            }
        }
        for y in 0..<map.rows {
            for x in 0..<map.columns {
                let c = JadeCell(x, y)
                guard map.insideRoom(c) else { continue }
                let profile = map.partitionProfile(c)
                if profile == .post {
                    // Project a run as one beam. Stop at the *top* rail of
                    // the next panel, or expose a finished post down to the floor.
                    let up = JadeCell(x,y-1)
                    if map.partitionProfile(up) == .post { continue }
                    var last = c
                    while map.partitionProfile(JadeCell(x,last.y+1)) == .post { last.y += 1 }
                    let next = JadeCell(x,last.y+1)
                    var px = map.postX(c)
                    // Follow the projecting panel up to its cap. A divider
                    // below a panel joins two rows up, a side return one.
                    // A free end never projects into the doorway above it.
                    let west = JadeCell(x-1,y), east = JadeCell(x+1,y)
                    let top: CGFloat
                    if map.wallBase(at: up) == up {
                        top = max(0, up.rect.minY - CGFloat(jadeUnit))
                    } else if map.wallBase(at: west) == west || map.wallBase(at: east) == east {
                        top = max(0, up.rect.minY)
                    } else {
                        top = c.rect.minY
                    }
                    let end = last.rect.maxY
                    let joinsBottom = map.partitionProfile(next) == .face
                    let sill = map.partitionProfile(next) == .sill
                    let rimEnd = !map.insideRoom(next) && map[last].surface != JadeInterior.outside
                    let bottom = joinsBottom ? end-24 : sill ? end + (map[next].surface == JadeInterior.outside ? 0 : 14) : end
                    let exposed = !joinsBottom && !sill && !rimEnd
                    let railEnd = exposed ? max(top+10, bottom-38) : bottom
                    var start = top
                    // A run can move from the centre of a tile to its edge
                    // at a cutout. Follow the snap line and bridge each step.
                    for row in c.y...last.y {
                        let step = JadeCell(x, row)
                        let nextX = map.postX(step)
                        guard nextX != px else { continue }
                        let turn = min(step.rect.minY-24, railEnd-10)
                        beam(x: px, top: start, bottom: turn+10)
                        if let cap {
                            let bridge = CGRect(x: min(px,nextX), y: turn, width: abs(px-nextX)+8, height: 24)
                            joints.append(piece(cap, bridge))
                        }
                        px = nextX
                        start = turn
                    }
                    beam(x: px, top: start, bottom: railEnd)
                    if rimEnd, let cap {
                        joints.append((cap, last.rect.offsetBy(dx: 0, dy: 14)))
                    }
                    if exposed { finishEnd(x: px, top: railEnd, bottom: bottom) }
                    if let pin {
                        joints.append((pin, CGRect(x: map.postX(c), y: top, width: 24, height: 24)))
                        let py = exposed ? railEnd-10 : rimEnd ? bottom-10 : railEnd
                        joints.append((pin, CGRect(x: px, y: py, width: 24, height: 24)))
                    }
                    continue
                }
                if profile == .sill {
                    let up = JadeCell(x, y-1)
                    let dy: CGFloat = map[c].surface == JadeInterior.outside ? 0 : 14
                    if dy > 0, map.partitionProfile(up) == .post, let upright {
                        trim.append((upright, c.rect.offsetBy(dx: postOffset(up), dy: 0)))
                    }
                    if let cap { trim.append(piece(cap, span(c, joining: up).offsetBy(dx: 0, dy: dy))) }
                    if map.partitionProfile(up) == .post, let pin {
                        trim.append((pin, c.rect.offsetBy(dx: postOffset(up), dy: dy)))
                    }
                    continue
                }
                if map.wallBase(at: c) == c {
                    let left = JadeCell(x-1, y), right = JadeCell(x+1, y)
                    // A side wing's automatic panel can meet a hand-drawn
                    // divider halfway through the next tile. Carry both
                    // the panel and its rail all the way to the timber.
                    func sidePost(_ side: JadeCell) -> JadeCell? {
                        if map.partitionProfile(side) == .post { return side }
                        let next = JadeCell(side.x, side.y+1)
                        if profile == nil && map.partitionProfile(next) == .post && map.wallBase(at: side) != side &&
                            map.insideRoom(side) && !map.gates.contains(where: { $0.rect.contains(side.centre) }) {
                            return next
                        }
                        return nil
                    }
                    let west = sidePost(left), east = sidePost(right)
                    let joins = (map.wallBase(at: left) == left || west != nil ? 1 : 0)
                        + (map.wallBase(at: right) == right || east != nil ? 2 : 0)
                    if let image = art.image(map[c].wallFinish ?? style.wall, frame: joins) {
                        let down = JadeCell(x, y+1)
                        let full = c.rect.union(JadeCell(x, y-1).rect)
                        let up = JadeCell(x, y-1)
                        let neighbour = map.partitionProfile(down) == .post ? down : up
                        let strip = profile == .face ? span(c, joining: neighbour) : c.rect
                        let face = CGRect(x: strip.minX, y: full.minY, width: strip.width, height: full.height)
                        walls.append(piece(image, face, alignRight: strip.maxX < full.maxX))
                        let top = max(0, full.minY)
                        for post in [west, east].compactMap({ $0 }) {
                            let px = map.postX(post)
                            let a = post.x < x ? px : strip.maxX
                            let b = post.x < x ? strip.minX : px+8
                            guard b > a else { continue }
                            let bridge = CGRect(x: a, y: full.minY, width: b-a, height: full.height)
                            walls.append(piece(image, bridge, alignRight: post.x > x))
                            if let cap { walls.append(piece(cap, CGRect(x: a, y: top, width: b-a, height: 24))) }
                            if post.y > y { beam(x: px, top: top, bottom: full.maxY) }
                            if let pin { joints.append((pin, CGRect(x: px, y: top, width: 24, height: 24))) }
                        }
                        if profile == .face {
                            if map.partitionProfile(up) == .post && map.partitionProfile(down) != .post {
                                finishEnd(x: map.postX(up), top: full.minY+10, bottom: full.maxY)
                            }
                            if let cap { walls.append(piece(cap, strip.offsetBy(dx: 0, dy: top - strip.minY))) }
                            // A painted panel replaces the perimeter tile. Restore its
                            // side rail over the new face, including the cap joint.
                            if map[c].surface != JadeInterior.outside {
                                for side in [left, right] where !map.insideRoom(side) {
                                    let px = side == left ? full.minX : full.maxX-8
                                    beam(x: px, top: top, bottom: full.maxY)
                                    if let pin {
                                        joints.append((pin, CGRect(x: px, y: top, width: 24, height: 24)))
                                    }
                                }
                            }
                        }
                    }
                }
                if profile != nil { continue }
                let edges = map.roomEdges(c)
                if edges != 0, let image = art.image(rim, frame: edges) { trim.append((image, c.rect)) }
                // Plug re-entrant corners where two beams meet diagonally.
                for dx in [-1, 1] where map.insideRoom(JadeCell(x+dx, y)) {
                    for dy in [-1, 1] where map.insideRoom(JadeCell(x, y+dy)) && !map.insideRoom(JadeCell(x+dx, y+dy)) {
                        if let image = art.image(rim) {
                            trim.append((image, c.rect.offsetBy(dx: dx < 0 ? 0 : 16, dy: dy < 0 ? 0 : 15)))
                        }
                    }
                }
            }
        }
        trim += joints
        trim += ends
    }

    func draw(in ctx: CGContext, visible: CGRect, foreground: Bool) {
        for piece in foreground ? trim : walls where piece.rect.intersects(visible) {
            ctx.jadeImage(piece.image, in: piece.rect)
        }
    }
}
