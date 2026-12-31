import SwiftUI

struct CanvasHost: NSViewRepresentable {
    let studio: Studio

    func makeNSView(context: Context) -> StudioCanvas { StudioCanvas(studio) }
    func updateNSView(_ view: StudioCanvas, context: Context) {
        view.fitIfNeeded(studio.fitRequest)
        view.needsDisplay = true
    }
}

/// Native mouse capture keeps a single stroke alive across the panel boundary.
/// Camera state belongs to the editor, never the document or playtest.
final class StudioCanvas: NSView {
    private let studio: Studio
    private let terrain = JadeRenderer.TerrainCache()
    private var timer: Timer?
    private var tracker: NSTrackingArea?
    private var fitted = -1
    private var pointer: CGPoint?
    private var down: CGPoint?
    private var previous: JadeCell?
    private var panStart: CGPoint?
    private var moving: [JadeObject] = []
    private var movingResident: JadeResident?
    private var marquee = false
    private var lineStroke = false
    private var spaceHeld = false

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    init(_ studio: Studio) {
        self.studio = studio
        super.init(frame: .zero)
        clipsToBounds = true
        studio.surface = self
        registerForDraggedTypes([.string, .fileURL])
    }

    required init?(coder: NSCoder) { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        timer?.invalidate()
        guard window != nil else { return }
        let timer = Timer(timeInterval: 1 / 12, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.window?.occlusionState.contains(.visible) == true,
                      !self.studio.playing else { return }
                self.needsDisplay = true
            }
        }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
        DispatchQueue.main.async { [weak self] in self?.focus() }
    }

    func focus() { window?.makeFirstResponder(self) }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracker { removeTrackingArea(tracker) }
        let area = NSTrackingArea(rect: bounds, options: [.activeInKeyWindow, .inVisibleRect, .mouseMoved, .mouseEnteredAndExited],
                                  owner: self, userInfo: nil)
        tracker = area
        addTrackingArea(area)
    }

    func fitIfNeeded(_ request: Int) {
        guard fitted != request else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.bounds.width > 0, self.fitted != request else { return }
            self.fitted = request
            self.fit()
        }
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        if newSize.width > 0 && newSize.height > 0 { fitIfNeeded(studio.fitRequest) }
    }

    func fit() {
        let size = studio.map.bounds.size
        studio.zoom = max(0.06, min(6, (bounds.width - 64) / size.width, (bounds.height - 64) / size.height))
        studio.pan = .zero
        needsDisplay = true
    }

    private var origin: CGPoint {
        let size = studio.map.bounds
        return CGPoint(x: bounds.midX + studio.pan.x - size.midX * studio.zoom,
                       y: bounds.midY + studio.pan.y - size.midY * studio.zoom)
    }

    private func world(_ location: CGPoint) -> CGPoint {
        let o = origin
        return CGPoint(x: (location.x - o.x) / studio.zoom, y: (location.y - o.y) / studio.zoom)
    }

    func zoom(_ factor: CGFloat, around location: CGPoint? = nil) {
        let point = location ?? CGPoint(x: bounds.midX, y: bounds.midY)
        let old = world(point)
        studio.zoom = max(0.06, min(12, studio.zoom * factor))
        let o = origin
        studio.pan.x += point.x - o.x - old.x * studio.zoom
        studio.pan.y += point.y - o.y - old.y * studio.zoom
        needsDisplay = true
    }

    override func magnify(with event: NSEvent) {
        zoom(1 + event.magnification, around: convert(event.locationInWindow, from: nil))
    }

    override func scrollWheel(with event: NSEvent) {
        if event.hasPreciseScrollingDeltas && !event.modifierFlags.contains(.command) {
            studio.pan.x += event.scrollingDeltaX
            studio.pan.y += event.scrollingDeltaY
        } else {
            let rate = event.hasPreciseScrollingDeltas ? 0.01 : 0.12
            zoom(exp(event.scrollingDeltaY * rate), around: convert(event.locationInWindow, from: nil))
        }
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        // AppKit may hand us the window's entire backing context. Clip in
        // view coordinates before applying the world camera or its overlays.
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.clip(to: bounds)
        ctx.setFillColor(JadeRenderer.color("131313"))
        ctx.fill(bounds)
        let map = studio.map, scale = studio.zoom, o = origin
        ctx.translateBy(x: o.x, y: o.y)
        ctx.scaleBy(x: scale, y: scale)
        ctx.setFillColor(JadeRenderer.color("262626"))
        ctx.fill(map.bounds)
        let seconds = Date.timeIntervalSinceReferenceDate
        let preview = stampPreview()
        JadeRenderer.draw(map, in: ctx, art: studio.art, seconds: seconds, time: map.time,
                          hidden: studio.hidden, cache: terrain, residents: studio.residents) { sprites in
            self.drawMargin(in: ctx, sprites: sprites, preview: preview, seconds: seconds)
        }
        ctx.interpolationQuality = .none
        ctx.clip(to: map.bounds)
        let visible = ctx.boundingBoxOfClipPath
        if studio.showGrid && scale >= 0.48 {
            ctx.setLineWidth(0.65 / scale)
            ctx.setStrokeColor(JadeRenderer.color("202020", alpha: 0.19))
            for x in 0...map.columns {
                ctx.move(to: CGPoint(x: x * jadeUnit, y: 0))
                ctx.addLine(to: CGPoint(x: CGFloat(x * jadeUnit), y: map.bounds.height))
            }
            for y in 0...map.rows {
                ctx.move(to: CGPoint(x: 0, y: y * jadeUnit))
                ctx.addLine(to: CGPoint(x: map.bounds.width, y: CGFloat(y * jadeUnit)))
            }
            ctx.strokePath()
        }
        func box(_ rect: CGRect, _ hex: String, fill: CGFloat = 0.14) {
            ctx.setFillColor(JadeRenderer.color(hex, alpha: fill))
            ctx.fill(rect)
            ctx.setStrokeColor(JadeRenderer.color(hex))
            ctx.stroke(rect, width: 1.6 / scale)
        }
        let heights = studio.tool == .height && scale >= 0.65
        let hoverCell = pointer.map { JadeCell(at: $0) }
        if studio.collisionVisible || heights {
            for y in 0..<map.rows {
                for x in 0..<map.columns {
                    let c = JadeCell(x, y)
                    guard visible.intersects(c.rect) else { continue }
                    if studio.collisionVisible {
                        let floor = map.roomFloor(c)
                        let blocked = map[c].impassable || floor.isNull
                        ctx.setFillColor(JadeRenderer.color(blocked ? "f33356" : "23ffa6",
                                                           alpha: map[c].blocked == nil ? 0.23 : 0.48))
                        ctx.fill(c.rect)
                        if !blocked && floor != c.rect {
                            ctx.setFillColor(JadeRenderer.color("f33356", alpha: 0.64))
                            ctx.addRect(c.rect)
                            ctx.addRect(floor)
                            ctx.fillPath(using: .evenOdd)
                        }
                        if !blocked && map[c].blocked == nil {
                            let front = CGFloat(JadeRelief.faceAbove(c, in: map))
                            let lip = CGFloat(JadeRelief.lipBelow(c, in: map))
                            ctx.setFillColor(JadeRenderer.color("f33356", alpha: 0.64))
                            if front > 0 { ctx.fill(c.rect.divided(atDistance: front, from: .minYEdge).slice) }
                            if lip > 0 { ctx.fill(c.rect.divided(atDistance: lip, from: .maxYEdge).slice) }
                        }
                    }
                    if heights && (studio.showHeights || c == hoverCell) {
                        let text = "\(map[c].height)" as NSString
                        text.draw(at: CGPoint(x: c.centre.x - 4, y: c.centre.y - 7), withAttributes: [
                            .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold),
                            .foregroundColor: NSColor.white, .backgroundColor: NSColor.black.withAlphaComponent(0.5)
                        ])
                    }
                }
            }
        }
        for item in map.objects where !studio.hidden.contains(item.layer) {
            let selected = studio.selection.contains(item.id)
            if (studio.collisionVisible || selected) && !item.block.isEmpty {
                box(item.footprint, "ff425a", fill: 0.5)
            }
            if selected, let entry = studio.art.entries[item.asset] {
                box(item.bounds(entry), "ffffff", fill: 0.08)
                if !item.interaction.isEmpty {
                    ctx.setFillColor(JadeRenderer.color("ffd75c"))
                    ctx.fillEllipse(in: CGRect(x: item.target.x - 3, y: item.target.y - 3, width: 6, height: 6))
                }
            }
        }
        if studio.gatesVisible {
            box(map.spawn.rect, "ffffff", fill: 0.36)
            ctx.setFillColor(JadeRenderer.color("222222"))
            ctx.fillEllipse(in: map.spawn.rect.insetBy(dx: 6, dy: 6))
            for gate in map.gates {
                let selected = gate.id == studio.selectedGate
                ctx.setFillColor(JadeRenderer.color("101010", alpha: selected ? 0.67 : 0.46))
                ctx.fill(gate.rect)
                let count = gate.columns * gate.rows
                box(gate.rect, selected ? "ffffff" : "242424", fill: 0)
                if selected && (2...64).contains(count) {
                    for i in 0..<count {
                        let c = JadeCell(gate.cell.x + i % gate.columns, gate.cell.y + i / gate.columns)
                        ctx.setStrokeColor(JadeRenderer.color("ffffff", alpha: 0.65))
                        ctx.stroke(c.rect, width: 0.8 / scale)
                        if scale >= 0.5 {
                            let text = "\(i+1)" as NSString
                            let attributes: [NSAttributedString.Key: Any] = [
                                .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .bold),
                                .foregroundColor: NSColor.white
                            ]
                            let size = text.size(withAttributes: attributes)
                            text.draw(at: CGPoint(x: c.centre.x - size.width/2, y: c.centre.y - size.height/2),
                                      withAttributes: attributes)
                        }
                    }
                    continue
                }
                let p = gate.cell.centre
                ctx.setStrokeColor(JadeRenderer.color("ffffff"))
                ctx.setLineWidth(2)
                ctx.move(to: CGPoint(x: p.x - 6, y: p.y))
                ctx.addLine(to: CGPoint(x: p.x + 6, y: p.y))
                ctx.addLine(to: CGPoint(x: p.x, y: p.y - 6))
                ctx.move(to: CGPoint(x: p.x + 6, y: p.y))
                ctx.addLine(to: CGPoint(x: p.x, y: p.y + 6))
                if gate.returnID != nil {
                    ctx.move(to: CGPoint(x: p.x, y: p.y - 6))
                    ctx.addLine(to: CGPoint(x: p.x - 6, y: p.y))
                    ctx.addLine(to: CGPoint(x: p.x, y: p.y + 6))
                }
                ctx.strokePath()
            }
        }
        if let resident = studio.resident, studio.canEdit(.characters) {
            box(resident.bounds, "ffffff", fill: 0.04)
        }
        if let c = studio.inspectedCell { box(c.rect, "ffffff") }
        if let point = pointer, panStart == nil {
            let c = JadeCell(at: point)
            if let npc = studio.placing, studio.canEdit(.characters), map.contains(c) {
                let valid = studio.placementScope.times.allSatisfy {
                    studio.world.placementIssue(c, in: map, at: $0, excluding: npc.id) == nil
                }
                box(c.rect, valid ? "ffffff" : "ff425a")
                ctx.setAlpha(valid ? 0.76 : 0.35)
                ctx.jadeImage(npc.appearance.sprite(), in: JadeResident(character: npc, cell: c).bounds)
            } else if let down, marquee {
                box(region(down, point), "ffffff")
            } else if let down, lineStroke {
                let a = JadeCell(at: down)
                ctx.setLineCap(.round)
                ctx.setStrokeColor(JadeRenderer.color("ffffff", alpha: 0.35))
                ctx.setLineWidth(CGFloat((studio.drawingRoomWalls ? 1 : studio.brush) * jadeUnit))
                ctx.move(to: a.centre)
                ctx.addLine(to: c.centre)
                ctx.strokePath()
            } else if let down, studio.tool == .rectangle || studio.tool == .gate {
                box(JadeCell(at: down).rect.union(c.rect), "ffffff")
            } else if studio.stampingObjects {
                drawStamp(preview, in: ctx, seconds: seconds, opacity: 0.62)
            } else if studio.drawingRoomWalls && studio.tool == .brush {
                if let base = map.wallBase(at: c), !map.hasPartition(c) {
                    box(base.rect.union(JadeCell(base.x, base.y-1).rect), "ffffff")
                } else { box(c.rect, "ffffff") }
            } else if studio.tool != .hand && studio.tool != .select {
                let cells = [StudioTool.height, .brush, .erase, .collision].contains(studio.tool) ? studio.square(c) : [c]
                if let a = cells.first, let b = cells.last { box(a.rect.union(b.rect), "ffffff") }
            }
        }
    }

    private func stampPreview() -> [JadeObject] {
        guard studio.stampingObjects, let pointer, panStart == nil else { return [] }
        let base = studio.anchor(pointer)
        var items = studio.prefab?.objects ?? studio.asset.map { [JadeObject($0, at: .zero)] } ?? []
        for i in items.indices {
            items[i].point.x += base.x
            items[i].point.y += base.y
            guard let asset = studio.art.entries[items[i].asset], studio.canEdit(items[i].layer),
                  studio.map.acceptsAnchor(items[i].point, for: asset) else { return [] }
        }
        return items
    }

    private func drawStamp(_ items: [JadeObject], in ctx: CGContext, seconds: Double, opacity: CGFloat) {
        ctx.setAlpha(opacity)
        for item in items {
            if let entry = studio.art.entries[item.asset],
               let sprite = studio.art.placedSprite(entry, at: item.point, seconds: seconds, wind: studio.map.wind) {
                let rect = item.bounds(entry)
                ctx.jadeImage(sprite.image, in: rect, mirror: item.flipped, bend: sprite.bend,
                              clips: studio.map.roomClips(rect))
            }
        }
    }

    /// Draw only the off-map fragments. No terrain, collision tint, or
    /// lighting pass extends onto the dark surface around the canvas.
    private func drawMargin(in ctx: CGContext, sprites: [JadeLighting.Sprite],
                            preview: [JadeObject], seconds: Double) {
        let map = studio.map.bounds, scale = studio.zoom
        let viewport = ctx.boundingBoxOfClipPath
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.addRect(viewport)
        ctx.addRect(map)
        ctx.clip(using: .evenOdd)
        var hover: UUID?
        if let pointer, !map.contains(pointer), panStart == nil {
            if studio.tool == .select || studio.tool == .sample { hover = studio.hit(pointer)?.id }
            if studio.tool == .erase && studio.layer.canPlace { hover = studio.hit(pointer, on: studio.layer)?.id }
        }
        for (object, image, rect, bend) in sprites {
            let extent = rect.insetBy(dx: -abs(bend), dy: 0)
            guard !map.contains(extent), viewport.intersects(extent) else { continue }
            let selected = studio.selection.contains(object.id)
            let focused = hover == object.id || selected
            ctx.setAlpha(focused ? 0.4 : map.contains(object.point) ? 0.08 : 0.17)
            ctx.jadeImage(image, in: rect, mirror: object.flipped, bend: bend, clips: studio.map.roomClips(rect))
            if focused {
                ctx.setAlpha(0.5)
                ctx.setStrokeColor(JadeRenderer.color("ffffff"))
                ctx.setLineDash(phase: 0, lengths: [4 / scale, 4 / scale])
                ctx.stroke(rect, width: 1 / scale)
                ctx.setLineDash(phase: 0, lengths: [])
                let r = 3 / scale
                ctx.setFillColor(JadeRenderer.color("ffffff"))
                ctx.fillEllipse(in: CGRect(x: object.point.x-r, y: object.point.y-r, width: r*2, height: r*2))
            }
        }
        drawStamp(preview, in: ctx, seconds: seconds, opacity: 0.28)
        if marquee, let down, let pointer {
            ctx.setAlpha(0.48)
            ctx.setStrokeColor(JadeRenderer.color("ffffff"))
            ctx.stroke(region(down, pointer), width: 1 / scale)
        }
    }

    private func region(_ a: CGPoint, _ b: CGPoint) -> CGRect {
        CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x-b.x), height: abs(a.y-b.y))
    }

    private func location(_ e: NSEvent) -> CGPoint { convert(e.locationInWindow, from: nil) }
    override func mouseMoved(with e: NSEvent) { pointer = world(location(e)); needsDisplay = true }
    override func mouseExited(with e: NSEvent) { if down == nil { pointer = nil; needsDisplay = true } }

    override func mouseDown(with e: NSEvent) {
        focus()
        let p = world(location(e)), c = JadeCell(at: p)
        if spaceHeld || studio.tool == .hand { startPan(e); return }
        pointer = p
        down = p
        studio.begin()
        let shift = e.modifierFlags.contains(.shift)
        lineStroke = shift && studio.tool == .brush && (studio.asset?.layer == .terrain || studio.drawingRoomWalls) &&
            studio.prefab == nil && studio.map.contains(c)
        if lineStroke { needsDisplay = true; return }
        switch studio.tool {
        case .select:
            if let id = studio.placingCharacter {
                studio.placeCharacter(id, at: c, scope: studio.placementScope)
            } else if let npc = studio.characterAt(p), !e.modifierFlags.contains(.option) {
                studio.clearSelection()
                studio.selectedCharacter = npc.id
                studio.layer = .characters
                studio.libraryTab = 2
                if e.clickCount == 2 { studio.characterDraft = npc.character }
                else { movingResident = npc }
            } else if studio.gatesVisible && studio.canEdit(.travel) && !e.modifierFlags.contains(.option),
               let gate = studio.map.gates.last(where: { $0.rect.contains(p) }) {
                studio.selectGate(gate.id)
            } else if let item = studio.hit(p, cycle: e.modifierFlags.contains(.option)) {
                studio.selectedCharacter = nil
                studio.selectedGate = nil
                studio.inspectedCell = nil
                studio.layer = item.layer
                if shift && studio.selection.contains(item.id) { studio.selection.remove(item.id) }
                else if shift { studio.selection.insert(item.id) }
                else if !studio.selection.contains(item.id) { studio.selection = [item.id] }
                moving = studio.selectedObjects
            } else {
                if !shift { studio.clearSelection() }
                marquee = true
            }
        case .sample:
            studio.sample(p, terrainOnly: shift)
            down = nil
        case .spawn:
            if studio.map.contains(c) && studio.canEdit(.travel) { studio.edit { $0.spawn = c } }
        case .fill:
            studio.paint(studio.map.flood(at: c, replacingWith: studio.stamp), at: p, option: false)
        case .rectangle, .gate, .hand: break
        default: stroke(p, option: e.modifierFlags.contains(.option))
        }
        needsDisplay = true
    }

    private func stroke(_ point: CGPoint, option: Bool) {
        let c = JadeCell(at: point)
        let objects = studio.stampingObjects || (studio.tool == .erase && studio.layer.canPlace)
        guard previous != c, objects || studio.map.contains(c) else { return }
        let from = previous ?? c
        let dx = c.x - from.x, dy = c.y - from.y
        let steps = max(1, abs(dx), abs(dy))
        for i in 1...steps {
            let f = Double(i) / Double(steps)
            let cell = JadeCell(from.x + Int((f * Double(dx)).rounded()), from.y + Int((f * Double(dy)).rounded()))
            let p = i == steps ? point : cell.centre
            if studio.stampingObjects {
                if previous == nil || (studio.prefab == nil && (studio.snap || studio.asset?.join == true)) {
                    studio.place(at: p)
                }
            } else {
                let singleWall = studio.tool == .brush && studio.drawingRoomWalls
                studio.paint(singleWall ? [cell] : studio.square(cell), at: p, option: option)
            }
        }
        previous = c
    }

    override func mouseDragged(with e: NSEvent) {
        let loc = location(e)
        if let panStart {
            studio.pan = CGPoint(x: loc.x - panStart.x, y: loc.y - panStart.y)
        } else if let down {
            let p = world(loc)
            pointer = p
            if let npc = movingResident {
                let next = CGPoint(x: npc.point.x + p.x - down.x, y: npc.point.y + p.y - down.y)
                studio.placeCharacter(npc.id, at: JadeCell(at: next), quietly: true)
            } else if !moving.isEmpty {
                studio.move(moving, by: CGPoint(x: p.x-down.x, y: p.y-down.y), quantize: studio.snap, cursor: p)
            } else if !lineStroke && [StudioTool.brush, .erase, .collision, .height].contains(studio.tool) {
                stroke(p, option: e.modifierFlags.contains(.option))
            }
        }
        needsDisplay = true
    }

    override func mouseUp(with e: NSEvent) {
        defer {
            studio.finish()
            down = nil
            previous = nil
            moving = []
            movingResident = nil
            marquee = false
            lineStroke = false
            panStart = nil
            needsDisplay = true
        }
        guard let down else { return }
        let p = world(location(e)), a = JadeCell(at: down), b = JadeCell(at: p)
        let map = studio.map
        if lineStroke && studio.tool == .brush {
            let end = JadeCell(min(map.columns-1, max(0, b.x)), min(map.rows-1, max(0, b.y)))
            stroke(a.centre, option: false)
            stroke(end.centre, option: false)
        } else if marquee {
            let box = region(down, p)
            if box.width * box.height > 4 {
                for item in map.objects where studio.canEdit(item.layer) {
                    if let entry = studio.art.entries[item.asset], box.intersects(item.bounds(entry)) { studio.selection.insert(item.id) }
                }
            } else if map.contains(b) && studio.selection.isEmpty { studio.inspectedCell = b }
        } else if studio.tool == .gate {
            studio.connect(from: a, to: b)
        } else if studio.tool == .rectangle {
            let x0 = max(0, min(a.x, b.x)), x1 = min(map.columns-1, max(a.x, b.x))
            let y0 = max(0, min(a.y, b.y)), y1 = min(map.rows-1, max(a.y, b.y))
            guard x1 >= x0, y1 >= y0 else { return }
            let cells = (y0...y1).flatMap { y in (x0...x1).map { JadeCell($0, y) } }
            studio.paint(cells, at: p, option: false)
        }
    }

    private func startPan(_ e: NSEvent) {
        let p = location(e)
        panStart = CGPoint(x: p.x - studio.pan.x, y: p.y - studio.pan.y)
    }
    override func otherMouseDown(with e: NSEvent) { startPan(e) }
    override func otherMouseDragged(with e: NSEvent) { mouseDragged(with: e) }
    override func otherMouseUp(with e: NSEvent) { mouseUp(with: e) }
    override func rightMouseDown(with e: NSEvent) { studio.sample(world(location(e)), terrainOnly: e.modifierFlags.contains(.shift)) }

    override func keyDown(with e: NSEvent) {
        guard !studio.playing, !e.modifierFlags.contains(.command) else { super.keyDown(with: e); return }
        let step: CGFloat = e.modifierFlags.contains(.shift) ? 24 : 1
        switch e.keyCode {
        case 49: spaceHeld = true
        case 51, 117: studio.deleteSelection()
        case 53: studio.clearSelection(); studio.use(.select)
        case 123...126:
            let delta = CGPoint(x: e.keyCode == 123 ? -step : e.keyCode == 124 ? step : 0,
                                y: e.keyCode == 126 ? -step : e.keyCode == 125 ? step : 0)
            if let person = studio.resident {
                let c = person.cell
                studio.placeCharacter(person.id, at: JadeCell(c.x + Int(delta.x/step), c.y + Int(delta.y/step)))
            } else { studio.move(studio.selectedObjects, by: delta, quantize: false) }
        default:
            if let tool = StudioTool.allCases.first(where: { $0.key == e.charactersIgnoringModifiers }) {
                studio.use(tool)
            } else {
                switch e.charactersIgnoringModifiers {
                case "[": studio.brush = max(1, studio.brush - 1)
                case "]": studio.brush = min(15, studio.brush + 1)
                case "f": studio.editSelection { $0.flipped.toggle() }
                case "0": fit()
                default: super.keyDown(with: e)
                }
            }
        }
    }

    override func keyUp(with e: NSEvent) {
        if e.keyCode == 49 { spaceHeld = false } else { super.keyUp(with: e) }
    }

    override func resignFirstResponder() -> Bool { spaceHeld = false; return super.resignFirstResponder() }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { .copy }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let p = world(convert(sender.draggingLocation, from: nil))
        if let raw = sender.draggingPasteboard.string(forType: .fileURL), let url = URL(string: raw),
           url.pathExtension.lowercased() == "png" {
            studio.pendingImage = url
            studio.sheet = .importing
            return true
        }
        guard let key = sender.draggingPasteboard.string(forType: .string) else { return false }
        if key.hasPrefix("character:"), let id = UUID(uuidString: String(key.dropFirst(10))),
           studio.world.characters.contains(where: { $0.id == id }) {
            studio.use(.select)
            studio.placeCharacter(id, at: JadeCell(at: p), scope: studio.placementScope)
            return true
        }
        if let id = UUID(uuidString: key), studio.world.prefabs.contains(where: { $0.id == id }) {
            studio.stampPrefab(id)
        } else if let entry = studio.art.entries[key], entry.category != "_internal" {
            studio.choose(key)
            if entry.layer == .terrain {
                studio.paint(studio.square(JadeCell(at: p)), at: p, option: false)
                return true
            }
        } else { return false }
        studio.place(at: p)
        return true
    }
}
