import AppKit

extension JadeMap {
    /// Early Tea house saves predate interior maps. Identify the original
    /// blocked, full-width back wall by its layout, not a mutable map name.
    mutating func upgradeLegacyRoom(using art: JadeArt) {
        guard interior == nil, rows >= 3, base == "wood",
              tiles.prefix(2 * columns).allSatisfy({ $0.blocked == true }) else { return }

        let stamps = objects.compactMap { item -> (UUID, JadeCell, String)? in
            guard let asset = art.builtins[item.asset], asset.isRoomWall else { return nil }
            let cell = JadeCell(at: CGPoint(x: item.point.x, y: item.point.y - 1))
            guard contains(cell), cell.base == item.point else { return nil }
            // Keep moved, interactive or otherwise customized objects intact.
            var plain = JadeObject(asset, at: cell.base)
            plain.id = item.id
            guard plain == item else { return nil }
            return (item.id, cell, item.asset)
        }
        let backing = stamps.filter { $0.1.y == 1 && $0.2 == "a_inside_plum" }
        guard Set(backing.map { $0.1.x }).count == columns else { return }

        interior = JadeInterior(wall: "a_inside_plum", timber: .cedar)
        // The room geometry now blocks these rows. Don't leave invisible
        // collision paint behind if the user later cuts the wall away.
        for i in 0..<(2 * columns) { tiles[i].blocked = nil }
        for (_, cell, finish) in stamps { paintRoomWall(at: cell, finish: finish) }
        let converted = Set(stamps.map { $0.0 })
        objects.removeAll { converted.contains($0.id) }
    }

    mutating func paintRoomWall(at cell: JadeCell, finish: String) {
        let base = wallBase(at: cell)
        if base == nil { self[cell].partition = true }
        self[base ?? cell].wallFinish = finish == interior?.wall ? nil : finish
    }

    /// Room beyond the edge for a whole giant tree or a prefab. Large
    /// imports can still reach into the map with just their tips.
    func acceptsAnchor(_ point: CGPoint, for asset: JadeAsset) -> Bool {
        let margin = CGFloat(jadeUnit * 12)
        let dx = max(margin, CGFloat(asset.width) / 2)
        let dy = max(margin, CGFloat(asset.height))
        return (-dx...bounds.maxX+dx).contains(point.x) && (-dy...bounds.maxY+dy).contains(point.y)
    }
}

extension JadeAsset {
    var halfTileSnap: Bool { !join && (layer == .furniture || views != nil || (layer == .ground && category == "Living")) }
}

extension Studio {
    func canEdit(_ layer: JadeLayer) -> Bool {
        !locked.contains(layer) && !hidden.contains(layer)
    }

    var stampingObjects: Bool {
        tool == .brush && (prefab != nil || (asset?.layer.canPlace == true && !drawingRoomWalls))
    }

    var drawingRoomWalls: Bool {
        prefab == nil && map.interior != nil && asset?.isRoomWall == true
    }

    func hit(_ point: CGPoint, on layer: JadeLayer? = nil, cycle: Bool = false) -> JadeObject? {
        let bounds = map.bounds, outside = !bounds.contains(point)
        let stack = map.objects.filter { object in
            guard (layer == nil || object.layer == layer), canEdit(object.layer),
                  let item = art.entries[object.asset] else { return false }
            let rect = object.bounds(item)
            if let clips = map.roomClips(rect), !clips.contains(where: { $0.contains(point) }) { return false }
            if !outside && bounds.contains(rect) { return rect.contains(point) }
            // Grab a padded root directly. Otherwise let clicks through
            // transparent corners of the large foreground canopies.
            if outside && hypot(point.x-object.point.x, point.y-object.point.y) <= 6/zoom { return true }
            guard rect.insetBy(dx: -rect.height * 0.03 - 2, dy: -2).contains(point) else { return false }
            return hitsArt(point, object, item)
        }.sorted { $0.z < $1.z }
        if cycle, let i = stack.lastIndex(where: { selection.contains($0.id) }), i > 0 { return stack[i-1] }
        return stack.last
    }

    private func hitsArt(_ point: CGPoint, _ object: JadeObject, _ asset: JadeAsset) -> Bool {
        // A small neighbourhood keeps thin, windblown leaves selectable.
        guard let sprite = art.placedSprite(asset, at: object.point, seconds: Date.timeIntervalSinceReferenceDate,
                                            wind: map.wind),
              let probe = CGContext(data: nil, width: 5, height: 5, bitsPerComponent: 8, bytesPerRow: 20,
                                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: JadeGround.bitmapInfo),
              let data = probe.data else { return false }
        probe.interpolationQuality = .none
        probe.translateBy(x: 2.5 - point.x, y: 2.5 - point.y)
        probe.jadeImage(sprite.image, in: object.bounds(asset), mirror: object.flipped, bend: sprite.bend)
        return withExtendedLifetime(probe) {
            UnsafeBufferPointer(start: data.assumingMemoryBound(to: UInt32.self), count: 25)
                .contains { $0 >> 24 > 32 }
        }
    }

    func sample(_ point: CGPoint, terrainOnly: Bool) {
        let cell = JadeCell(at: point)
        if !terrainOnly, let item = hit(point) {
            choose(item.asset)
        } else if !terrainOnly, let base = map.hasPartition(cell) ? cell : map.wallBase(at: cell), let style = map.interior {
            choose(map[base].wallFinish ?? style.wall)
        } else if map.contains(cell) {
            choose(map[cell].surface)
        }
    }

    func paint(_ cells: [JadeCell], at point: CGPoint, option: Bool) {
        let mode = tool, target = layer, selected = stamp
        if mode == .erase && !canEdit(target) { return }
        if mode == .erase && target == .characters {
            if let npc = characterAt(point) { unplaceCharacter(npc.id) }
            return
        }
        if drawingRoomWalls && (mode == .brush || mode == .rectangle) {
            if mode == .rectangle, let a = cells.first, let b = cells.last {
                drawWalls(cells.filter { $0.x == a.x || $0.x == b.x || $0.y == a.y || $0.y == b.y })
            } else {
                drawWalls([JadeCell(at: point)])
            }
            return
        }
        if [.fill, .brush, .rectangle].contains(mode) && asset?.layer != .terrain { return }
        if mode == .erase && target.canPlace {
            guard let object = hit(point, on: target) else {
                if target == .buildings && map.interior != nil {
                    eraseRoomCell(JadeCell(at: point))
                }
                return
            }
            edit { $0.objects.removeAll { $0.id == object.id } }
            selection.remove(object.id)
            return
        }
        if mode == .erase && target == .travel {
            if let gate = map.gates.first(where: { $0.rect.contains(point) }) { removeGate(gate) }
            return
        }
        let collision = mode == .collision || (mode == .erase && target == .collisions)
        guard canEdit(collision ? .collisions : .terrain) else { return }
        if (mode == .erase && target == .terrain && map.interior != nil) ||
            ([.brush, .fill, .rectangle].contains(mode) && selected == JadeInterior.outside) {
            cutRoom(cells)
            return
        }
        let level = elevation, adjustment = elevationBrush, flag = passage.flag
        let baseline = mode == .height ? strokeOrigin : nil
        edit { map in
            for c in cells where map.contains(c) {
                let i = map.index(c)
                if collision {
                    map.tiles[i].blocked = mode == .erase || option ? nil : flag
                } else if let baseline {
                    map.tiles[i].height = adjustment.height(from: baseline.tiles[i].height, level: level, reversed: option)
                } else if mode == .erase {
                    map.tiles[i].surface = map.base
                    map.tiles[i].height = 0
                } else {
                    map.tiles[i].surface = selected
                }
            }
        }
    }

    /// Cut real holes, not a coat of the base floor. Preserve independent
    /// furnishings, travel links and any data on protected layers.
    func cutRoom(_ cells: [JadeCell]) {
        guard canEdit(.terrain) else { return }
        let cut = Set(cells.filter(map.contains))
        guard !cut.isEmpty else { return }
        let walls = canEdit(.buildings), collisions = canEdit(.collisions)
        let entries = art.entries
        edit { map in
            if map.interior == nil { map.interior = JadeInterior() }
            for cell in cut {
                let i = map.index(cell)
                map.tiles[i].surface = JadeInterior.outside
                map.tiles[i].height = 0
                if collisions { map.tiles[i].blocked = nil }
                if walls {
                    map.tiles[i].wallFinish = nil
                    map.tiles[i].partition = nil
                }
            }
            if walls {
                // Pre-partition maps may still have loose wall stamps.
                map.objects.removeAll { item in
                    guard item.layer == .buildings, entries[item.asset]?.isRoomWall == true else { return false }
                    return cut.contains(JadeCell(at: CGPoint(x: item.point.x, y: item.point.y - 1)))
                }
            }
        }
    }

    func eraseRoomCell(_ cell: JadeCell) {
        guard map.interior != nil, map.contains(cell) else { return }
        if map[cell].partition == true {
            guard canEdit(.buildings) else { return }
            edit {
                $0[cell].partition = nil
                $0[cell].wallFinish = nil
            }
        } else if let base = map.wallBase(at: cell) {
            cutRoom([base, JadeCell(base.x, base.y-1)])
        } else if map.roomEdges(cell) != 0 || layer == .terrain || tool == .select {
            cutRoom([cell])
        }
    }

    private func drawWalls(_ cells: [JadeCell]) {
        guard canEdit(.buildings) else { return }
        let finish = stamp
        edit { map in
            for cell in cells where map.contains(cell) {
                map.paintRoomWall(at: cell, finish: finish)
            }
        }
    }

    func square(_ cell: JadeCell) -> [JadeCell] {
        (0..<(brush * brush)).map { i in
            JadeCell(cell.x + i % brush - brush / 2, cell.y + i / brush - brush / 2)
        }
    }

    func anchor(_ point: CGPoint) -> CGPoint {
        let cell = JadeCell(at: point)
        if prefab == nil, let asset, asset.mountsOnWall, (snap || asset.isRoomWall),
           let base = map.panelAnchor(at: cell) { return base.base }
        if prefab == nil, snap, let asset, asset.halfTileSnap {
            let step = CGFloat(jadeUnit) / 2
            let grid = CGPoint(x: (point.x / step).rounded() * step, y: (point.y / step).rounded() * step)
            if asset.views != nil, let flush = wallSnap(point, grid: grid, asset: asset, block: asset.defaultBlock) {
                return flush
            }
            return grid
        }
        return snap || asset?.join == true ? cell.base : CGPoint(x: point.x.rounded(), y: point.y.rounded())
    }

    /// The lower half of the last wall tile and upper half of the first
    /// floor tile share a snap target: the back of the feet at the seam.
    private func wallSnap(_ cursor: CGPoint, grid: CGPoint, asset: JadeAsset, block: CGRect) -> CGPoint? {
        guard map.interior != nil else { return nil }
        let cell = JadeCell(at: cursor)
        guard map.contains(cell) else { return nil }
        let above = JadeCell(cell.x, cell.y-1)
        var target = grid
        var probe = cursor
        var front = false
        // Quantize the split in world pixels, independent of canvas zoom.
        let y = cursor.y.rounded()
        let panel = map.panelAnchor(at: cell) ?? (y <= cell.centre.y && map.wallBase(at: above) == above ? above : nil)
        if let wall = panel {
            front = true
            target.y = wall.base.y
            probe.y = wall.centre.y
            let below = JadeCell(wall.x,wall.y+1)
            let floor = map.roomFloor(below)
            if y >= wall.centre.y && !floor.isNull {
                target.y = floor.minY - block.minY
                probe.y = below.centre.y
            }
        }
        guard let span = map.roomSpan(at: probe) else { return front ? target : nil }
        let half = max(CGFloat(asset.width)/2, -block.minX, block.maxX)
        let lo = span.lowerBound + half, hi = span.upperBound - half
        let x = cursor.x.rounded()
        // Include the near half of the first floor tile even when a
        // divider is inset into the middle of its structural tile.
        let row = JadeCell(at: probe).y
        let leftPost = map.partitionProfile(JadeCell(cell.x-1,row)) == .post
        let rightPost = map.partitionProfile(JadeCell(cell.x+1,row)) == .post
        let reach = CGFloat(jadeUnit)/2
        if lo > hi { target.x = (lo+hi)/2 }
        else if x <= span.lowerBound + reach || (leftPost && x <= cell.centre.x) { target.x = lo }
        else if x >= span.upperBound - reach || (rightPost && x >= cell.centre.x) { target.x = hi }
        else { target.x = min(hi, max(lo, target.x)) }
        return front || target.x != grid.x ? target : nil
    }

    func turnFurniture(_ object: JadeObject, to id: String) {
        guard canEdit(object.layer), let old = art.entries[object.asset], old.views?.contains(id) == true,
              let next = art.entries[id] else { return }
        let defaults = old.defaultBlock
        let replacement = next.defaultBlock
        let span = map.roomSpan(at: CGPoint(x: object.point.x, y: object.point.y-1))
        editSelection { item in
            guard item.id == object.id else { return }
            if item.block == defaults {
                // Preserve the back edge (including a flush wall placement).
                item.point.y += defaults.minY - replacement.minY
                item.block = replacement
                if let span {
                    let lo = span.lowerBound + CGFloat(next.width)/2
                    let hi = span.upperBound - CGFloat(next.width)/2
                    let original = object.bounds(old)
                    if lo > hi { item.point.x = (lo+hi)/2 }
                    else if original.minX <= span.lowerBound { item.point.x = lo }
                    else if original.maxX >= span.upperBound { item.point.x = hi }
                    else { item.point.x = min(hi, max(lo, item.point.x)) }
                }
            }
            item.asset = id
            item.flipped = false
        }
    }

    func place(at point: CGPoint) {
        if let prefab {
            paste(prefab.objects, shift: anchor(point))
        } else if let asset, asset.layer.canPlace, canEdit(asset.layer) {
            if drawingRoomWalls {
                drawWalls([JadeCell(at: point)])
                return
            }
            let object = JadeObject(asset, at: anchor(point))
            guard map.acceptsAnchor(object.point, for: asset) else { return }
            guard !map.objects.contains(where: { $0.point == object.point && $0.asset == object.asset }) else { return }
            edit { $0.objects.append(object) }
            selection = [object.id]
        }
    }

    func paste(_ items: [JadeObject], shift: CGPoint) {
        var copies = items
        guard !items.isEmpty, items.allSatisfy({ canEdit($0.layer) }) else {
            status = "Unlock and show the affected layers"
            return
        }
        for i in copies.indices {
            copies[i].id = UUID()
            copies[i].point.x += shift.x
            copies[i].point.y += shift.y
            guard let entry = art.entries[copies[i].asset], map.acceptsAnchor(copies[i].point, for: entry) else {
                status = "Move the selection closer to the map"
                return
            }
        }
        edit { $0.objects += copies }
        selection = Set(copies.map(\.id))
    }

    func move(_ originals: [JadeObject], by delta: CGPoint, quantize: Bool, cursor: CGPoint? = nil) {
        guard !originals.isEmpty else { return }
        let furniture = originals.allSatisfy { art.entries[$0.asset]?.halfTileSnap == true }
        let unit = quantize ? CGFloat(jadeUnit) / (furniture ? 2 : 1) : 1
        let dx = (delta.x / unit).rounded() * unit, dy = (delta.y / unit).rounded() * unit
        var positions = [UUID: CGPoint]()
        for object in originals {
            var p = CGPoint(x: object.point.x + dx, y: object.point.y + dy)
            guard let entry = art.entries[object.asset] else { return }
            if quantize, originals.count == 1, entry.views != nil, let cursor,
               let flush = wallSnap(cursor, grid: p, asset: entry, block: object.block) {
                p = flush
            }
            guard map.acceptsAnchor(p, for: entry) else { return }
            positions[object.id] = p
        }
        editSelection { item in
            if let p = positions[item.id] { item.point = p }
        }
    }

    func createPrefab(_ name: String) {
        var items = selectedObjects
        guard let origin = items.first?.point else { return }
        for i in items.indices {
            items[i].point.x -= origin.x
            items[i].point.y -= origin.y
        }
        change { $0.prefabs.append(JadePrefab(name: name, objects: items)) }
        libraryTab = 0
        category = "Prefabs"
        query = ""
    }

    func stampPrefab(_ id: UUID) {
        clearSelection()
        prefabID = id
        tool = .brush
        surface?.focus()
    }

    func addSprites(sheet: Data, name: String, width: Int, height: Int, animation: Bool,
                    fps: Double, destination: JadeLayer, blocking: Bool, lit: Bool) throws {
        guard let image = JadeArt.decode(sheet), width > 0, height > 0, width <= 1024, height <= 1024,
              image.width % width == 0, image.height % height == 0 else {
            throw JadeIssue("Frame dimensions must evenly divide the PNG and be at most 1024 pixels.")
        }
        let cols = image.width / width, rows = image.height / height
        guard cols * rows <= 256 else { throw JadeIssue("Import at most 256 frames at once.") }
        let frames = (0..<(cols * rows)).map { i in [i % cols * width, i / cols * height, width, height] }
        var entries: [JadeAsset] = []
        for (i, frame) in frames.enumerated() {
            let data: Data
            if animation || frames.count == 1 {
                data = sheet
            } else {
                guard let crop = image.cropping(to: CGRect(x: frame[0], y: frame[1], width: width, height: height)),
                      let png = NSBitmapImageRep(cgImage: crop).representation(using: .png, properties: [:])
                else { throw JadeIssue("Couldn’t read frame \(i + 1).") }
                data = png
            }
            let entry = JadeAsset(id: "custom_\(UUID().uuidString)",
                                  name: animation || frames.count == 1 ? name : "\(name) \(i + 1)",
                                  category: "Imported", layer: destination,
                                  frames: animation ? frames : [[0, 0, width, height]], fps: animation ? fps : 0, join: false,
                                  block: blocking ? CGSize(width: width, height: min(height, 10)) : .zero,
                                  light: lit ? JadeLight() : nil, png: data)
            entries.append(entry)
            if animation { break }
        }
        change { $0.imports.append(contentsOf: entries) }
        libraryTab = 0
        category = "Imported"
        query = ""
        if let first = entries.first { choose(first.id) }
    }
}
