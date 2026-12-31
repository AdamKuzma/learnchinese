import CoreGraphics
import Foundation

extension CGContext {
    // All clients use a flipped (top-left) context.
    func jadeImage(_ image: CGImage, in rect: CGRect, mirror: Bool = false, bend: CGFloat = 0,
                   clips: [CGRect]? = nil) {
        if clips?.isEmpty == true { return }
        saveGState()
        if let clips { clip(to: clips) }
        translateBy(x: mirror ? rect.maxX : rect.minX, y: rect.maxY)
        // Lean the crown in world space. The root and collision box stay put.
        concatenate(CGAffineTransform(a: mirror ? -1 : 1, b: 0, c: bend / rect.height, d: -1, tx: 0, ty: 0))
        draw(image, in: CGRect(origin: .zero, size: rect.size))
        restoreGState()
    }
}

enum JadeRenderer {
    static func color(_ hex: String, alpha: CGFloat = 1) -> CGColor {
        let value = UInt32(hex.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16) ?? 0xffb755
        return CGColor(red: CGFloat(value >> 16 & 255) / 255, green: CGFloat(value >> 8 & 255) / 255,
                       blue: CGFloat(value & 255) / 255, alpha: alpha)
    }

    // Draw after lighting so the outline and gold stay legible at night.
    private static let questionPixels = [
        "..xxxxx..",
        ".xhhgggx.",
        "xhgxxxggx",
        "xggx.xggx",
        ".xx.xggx.",
        "...xggx..",
        "...xggx..",
        "....xx...",
        "...xhhx..",
        "...xggx..",
        "....xx..."
    ]

    static func questMarker(above bounds: CGRect, in ctx: CGContext, seconds: Double) {
        let lift: CGFloat = seconds.truncatingRemainder(dividingBy: 3) < 1.5 ? 0 : 1
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setShouldAntialias(false)
        ctx.translateBy(x: bounds.midX - 5, y: bounds.minY - CGFloat(questionPixels.count) - 2 - lift)
        for (symbol, hex) in [("x" as Character, "45221c"), ("g", "ffbd32"), ("h", "fff6b5")] {
            ctx.setFillColor(color(hex))
            for (y, row) in questionPixels.enumerated() {
                for (x, pixel) in row.enumerated() where pixel == symbol {
                    ctx.fill(CGRect(x: x, y: y, width: 1, height: 1))
                }
            }
        }
    }

    /// The caller establishes the camera transform and any screen clipping.
    static func draw(_ map: JadeMap, in ctx: CGContext, art: JadeArt, seconds: Double,
                     time: JadeTime, hidden: Set<JadeLayer> = [], walker: JadeWalker? = nil,
                     cache: TerrainCache? = nil, residents: [JadeResident] = [],
                     field: JadeField? = nil, daylight: JadeDaylight? = nil,
                     overflow: (([JadeLighting.Sprite]) -> Void)? = nil) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.interpolationQuality = .none
        ctx.setShouldAntialias(false)
        let viewport = ctx.boundingBoxOfClipPath
        let visible = viewport.intersection(map.bounds)
        let showOverflow = overflow != nil && !map.bounds.contains(viewport)
        guard showOverflow || !visible.isEmpty else { return }
        var sprites = objectSprites(map, art: art, seconds: seconds, field: field, hidden: hidden,
                                    visible: showOverflow ? viewport : visible)
        let lamps = hidden.contains(.lighting) ? [] : map.objects.filter {
            $0.light != nil && !hidden.contains($0.layer) && field?.replaced.contains($0.id) != true
        }
        if !hidden.contains(.characters) {
            for resident in residents where resident.bounds.insetBy(dx: -40, dy: -20).intersects(viewport) {
                let pose = resident.character.appearance.sprite(facing: resident.facing, frame: resident.frame)
                sprites.append((JadeObject(resident), pose, resident.bounds, 0))
            }
        }
        sprites.sort { $0.object.z < $1.object.z }
        // Only the editing canvas requests the spill. Reuse resolved frames,
        // joins and wind offsets so moving leaves line up across the crop.
        if showOverflow { overflow?(sprites) }
        guard !visible.isEmpty else { return }
        ctx.clip(to: map.bounds)
        let sky = daylight ?? JadeDaylight(time)
        let cache = cache ?? TerrainCache()
        let room = hidden.contains(.buildings) ? nil : cache.room(for: map, art: art)
        JadeLighting.render(sky, in: ctx, rect: visible.integral, art: art, seconds: seconds,
                            lamps: lamps, player: walker, ambient: (map.interior?.ambient ?? 0) * sky.night) { scene, emitters in
            if !hidden.contains(.terrain) {
                cache.draw(map, scene, art, visible, seconds)
                ripples(map, scene, visible, seconds, sky.night)
            }
            room?.draw(in: scene, visible: visible, foreground: false)
            for (item, image, rect, bend) in sprites where item.layer == .ground {
                scene.jadeImage(image, in: rect, mirror: item.flipped, bend: bend, clips: map.roomClips(rect))
            }
            JadeLighting.shadows(sprites, in: scene, sky: sky, visible: visible, lamps: emitters)
            var player = walker
            for (item, image, rect, bend) in sprites where item.layer != .ground && rect.insetBy(dx: -abs(bend), dy: 0).intersects(visible) {
                if let person = player, person.point.y < item.z {
                    drawPlayer(person, scene, art, seconds)
                    player = nil
                }
                scene.jadeImage(image, in: rect, mirror: item.flipped, bend: bend, clips: map.roomClips(rect))
            }
            if let person = player { drawPlayer(person, scene, art, seconds) }
            room?.draw(in: scene, visible: visible, foreground: true)
        }
    }

    private static func objectSprites(_ map: JadeMap, art: JadeArt, seconds: Double, field: JadeField?,
                                      hidden: Set<JadeLayer>, visible: CGRect) -> [JadeLighting.Sprite] {
        var objects = map.objects.filter { !hidden.contains($0.layer) && field?.replaced.contains($0.id) != true }
        if let field, !hidden.contains(.nature) {
            for (cell, plant) in field.plants where cell.rect.intersects(visible) {
                var object = plant.object
                object.asset = plant.crop.asset(plant.stage(at: seconds))
                objects.append(object)
            }
        }
        let runs = Set(objects.compactMap { object -> JoinKey? in
            guard art.entries[object.asset]?.join == true else { return nil }
            return JoinKey(object)
        })
        var sprites = [JadeLighting.Sprite]()
        for object in objects {
            guard let asset = art.entries[object.asset] else { continue }
            let rect = object.bounds(asset)
            guard rect.insetBy(dx: -rect.height, dy: -rect.height * 0.5).intersects(visible) else { continue }
            var joins = 0
            if asset.join {
                let stride = object.flipped ? -asset.width : asset.width
                if runs.contains(JoinKey(object, dx: -stride)) { joins += 1 }
                if runs.contains(JoinKey(object, dx: stride)) { joins += 2 }
            }
            if let sprite = art.placedSprite(asset, at: object.point, seconds: seconds, wind: map.wind, joins: joins) {
                sprites.append((object, sprite.image, rect, sprite.bend))
            }
        }
        return sprites
    }

    static func object(at point: CGPoint, in map: JadeMap, art: JadeArt, seconds: Double,
                       field: JadeField? = nil) -> JadeObject? {
        guard map.bounds.contains(point),
              let probe = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: JadeGround.bitmapInfo)
        else { return nil }
        probe.interpolationQuality = .none
        probe.translateBy(x: 0.5 - point.x, y: 0.5 - point.y)
        let pixel = CGRect(x: point.x - 0.5, y: point.y - 0.5, width: 1, height: 1)
        let sprites = objectSprites(map, art: art, seconds: seconds, field: field, hidden: [],
                                    visible: pixel).sorted { $0.object.z < $1.object.z }
        for ground in [false, true] {
            for (item, image, rect, bend) in sprites.reversed() where (item.layer == .ground) == ground {
                probe.clear(pixel)
                probe.jadeImage(image, in: rect, mirror: item.flipped, bend: bend, clips: map.roomClips(rect))
                if let data = probe.data, data.load(as: UInt32.self) >> 24 > 32 { return item }
            }
        }
        return nil
    }

    private struct JoinKey: Hashable {
        let id: String
        let x, y: Int
        init(_ object: JadeObject, dx: Int = 0) {
            id = object.asset
            x = Int(object.point.x.rounded()) + dx
            y = Int(object.point.y.rounded())
        }
    }

    private static func drawPlayer(_ player: JadeWalker, _ ctx: CGContext, _ art: JadeArt, _ seconds: Double) {
        guard let frame = art.image("hero_\(player.facing)", frame: player.walking ? Int(seconds / 0.12) : 1) else { return }
        let x = player.point.x.rounded(), y = player.point.y.rounded()
        ctx.setFillColor(color("171324", alpha: 0.28))
        ctx.fillEllipse(in: CGRect(x: x - 11, y: y - 4, width: 22, height: 8))
        let w = CGFloat(frame.width), h = CGFloat(frame.height)
        ctx.jadeImage(frame, in: CGRect(x: x - w / 2, y: y - h, width: w, height: h), mirror: player.right)
    }

    /// Per viewport, not serialized. Reuse 12×12 terrain patches while the
    /// camera moves; a brush stroke only invalidates its tiles and their seams.
    final class TerrainCache {
        private let span = 12
        private var mapID: UUID?
        private var meadow: JadeMeadow?
        private var tiles: [JadeTile] = []
        private var patches: [JadeCell: Patch] = [:]
        private var interior: JadeRoomDrawing?

        func room(for map: JadeMap, art: JadeArt) -> JadeRoomDrawing? {
            guard let style = map.interior else { interior = nil; return nil }
            if interior?.matches(map) != true {
                interior = JadeRoomDrawing(map, style: style, art: art)
            }
            return interior
        }

        private struct Patch {
            let image: CGImage
            let expires: Double
        }

        func draw(_ map: JadeMap, _ ctx: CGContext, _ art: JadeArt, _ visible: CGRect, _ seconds: Double) {
            if map.id != mapID || tiles.count != map.tiles.count || meadow != map.meadow {
                mapID = map.id
                meadow = map.meadow
                patches.removeAll(keepingCapacity: true)
            } else if tiles != map.tiles {
                let radius = max(JadeGround.samplingRadius, JadeRelief.samplingRadius)
                for i in tiles.indices where tiles[i] != map.tiles[i] {
                    let x = i % map.columns, y = i / map.columns
                    for row in max(0, y-radius)/span...(y+radius)/span {
                        for col in max(0, x-radius)/span...(x+radius)/span { patches[JadeCell(col, row)] = nil }
                    }
                }
            }
            tiles = map.tiles
            let side = jadeUnit * span
            for row in Int(visible.minY)/side...Int(visible.maxY)/side {
                for col in Int(visible.minX)/side...Int(visible.maxX)/side {
                    let key = JadeCell(col, row)
                    let rect = CGRect(x: col*side, y: row*side, width: side, height: side).intersection(map.bounds)
                    if rect.isEmpty || rect.isNull { continue }
                    if let patch = patches[key], patch.expires > seconds {
                        ctx.jadeImage(patch.image, in: rect)
                        continue
                    }
                    guard let buffer = CGContext(data: nil, width: Int(rect.width), height: Int(rect.height),
                                                  bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                                  bitmapInfo: JadeGround.bitmapInfo) else {
                        terrain(map, ctx, art, rect, seconds, painted: false)
                        continue
                    }
                    JadeGround.paint(map, art.ground, rect, buffer)
                    buffer.translateBy(x: -rect.minX, y: rect.maxY)
                    buffer.scaleBy(x: 1, y: -1)
                    buffer.interpolationQuality = .none
                    buffer.setShouldAntialias(false)
                    let expiry = terrain(map, buffer, art, rect, seconds)
                    JadeRelief.paint(map, rect, buffer)
                    connectRamps(map, buffer, art, rect)
                    if let image = buffer.makeImage() {
                        patches[key] = Patch(image: image, expires: expiry)
                        ctx.jadeImage(image, in: rect)
                    }
                }
            }
        }
    }

    @discardableResult
    private static func terrain(_ map: JadeMap, _ ctx: CGContext, _ art: JadeArt, _ visible: CGRect,
                                _ seconds: Double, painted: Bool = true) -> Double {
        var expires = Double.infinity
        let lo = JadeCell(at: visible.origin), hi = JadeCell(at: CGPoint(x: visible.maxX.nextDown, y: visible.maxY.nextDown))
        for y in max(0, lo.y)...min(hi.y, map.rows - 1) {
            for x in max(0, lo.x)...min(hi.x, map.columns - 1) {
                let cell = JadeCell(x, y), tile = map[cell], rect = cell.rect
                if !painted || !JadeGround.organic.contains(tile.surface) {
                    let seed = (x * 73856093 ^ y * 19349663 ^ x * y * 4591) % 101
                    guard let asset = art.entries[tile.surface],
                          let image = art.sprite(asset, seconds: seconds, seed: seed) else { continue }
                    if asset.fps > 0 && asset.frames.count > 1 {
                        expires = min(expires, (floor(seconds * asset.fps) + 1) / asset.fps)
                    }
                    ctx.jadeImage(image, in: rect)
                }
            }
        }
        return expires
    }

    /// Centre the stair treads on a climb, including when the two cells
    /// belong to different patches. Leave level-ground stairs untouched.
    private static func connectRamps(_ map: JadeMap, _ ctx: CGContext, _ art: JadeArt, _ rect: CGRect) {
        let lo = JadeCell(at: rect.origin), hi = JadeCell(at: CGPoint(x: rect.maxX, y: rect.maxY))
        guard map.rows > 1 else { return }
        for y in max(0, lo.y-1)...min(map.rows-2, hi.y-1) {
            for x in lo.x..<hi.x {
                let north = JadeCell(x,y), south = JadeCell(x,y+1)
                let a = map[north], b = map[south]
                guard a.height == b.height+1, a.ramp || b.ramp else { continue }
                let ramp = a.ramp ? a : b
                guard let image = art.image(ramp.surface) else { continue }
                ctx.jadeImage(image, in: north.rect.offsetBy(dx: 0, dy: CGFloat(jadeUnit / 2)))
            }
        }
    }

    // Keep the time-varying part of water independent of the cached banks.
    private static func ripples(_ map: JadeMap, _ ctx: CGContext, _ visible: CGRect, _ seconds: Double, _ night: Double) {
        let lo = JadeCell(at: visible.origin), hi = JadeCell(at: CGPoint(x: visible.maxX, y: visible.maxY))
        let tick = Int(seconds * 5)
        ctx.setFillColor(red: (213 + 16*night)/255, green: 1 - 5*night/255, blue: (248 + 7*night)/255,
                         alpha: 0.54 + 0.33*night)
        for y in lo.y...min(hi.y, map.rows - 1) {
            for x in lo.x...min(hi.x, map.columns - 1) where JadeGround.water.contains(map[JadeCell(x, y)].surface) {
                if JadeRelief.faceAbove(JadeCell(x,y), in: map) > 0 { continue }
                let seed = Int(JadeGround.hash(x, y))
                let phase = (tick + seed) % 15
                guard phase < 9 else { continue }
                let width = 5 - abs(4 - phase)
                let px = x * jadeUnit + 5 + seed % 7 + phase / 2
                let py = y * jadeUnit + 12 + seed / 19 % 6
                ctx.fill(CGRect(x: px, y: py, width: width, height: 1))
                if phase == 4 || (night >= 0.5 && width >= 3) {
                    ctx.fill(CGRect(x: px-2, y: py+2, width: width - 2, height: 1))
                }
            }
        }
    }
}
