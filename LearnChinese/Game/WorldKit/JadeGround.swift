import CoreGraphics
import Foundation

/// Builds the organic part of a terrain patch at native pixel resolution.
/// The painted cells are samples at tile centres, rather than square cutouts.
/// Coordinates for noise and interpolation are global, even across patches.
enum JadeGround {
    static let grasses: Set<String> = ["grass", "moss", "dry", "lawn", "clover", "bloom", "sage"]
    static let water: Set<String> = ["water", "deep_water"]
    private static let trails: Set<String> = ["path", "dirt", "sand", "gravel", "stone", "brick", "flag"]
    static let organic = grasses.union(water).union(trails).union(["soil"])
    static let samplingRadius = 3
    static let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue

    // A few hundred KB of native, opaque 0xAARRGGBB texels. Only the organic
    // tiles use this path. Imported sheets and constructed surfaces stay exact.
    struct Textures {
        var samples: [String: [[UInt32]]] = [:]

        init(art: JadeArt) {
            for id in organic {
                guard let asset = art.entries[id] else { continue }
                samples[id] = asset.frames.indices.compactMap { i -> [UInt32]? in
                    guard let image = art.image(id, frame: i),
                          let buffer = CGContext(data: nil, width: jadeUnit, height: jadeUnit, bitsPerComponent: 8,
                                                 bytesPerRow: jadeUnit * 4, space: CGColorSpaceCreateDeviceRGB(),
                                                 bitmapInfo: bitmapInfo), let bytes = buffer.data else { return nil }
                    buffer.draw(image, in: CGRect(x: 0, y: 0, width: jadeUnit, height: jadeUnit))
                    return Array(UnsafeBufferPointer(start: bytes.assumingMemoryBound(to: UInt32.self), count: jadeUnit * jadeUnit))
                }
            }
        }
    }

    private enum Kind { case grass, path, river, soil }
    private struct Sample {
        let id: String
        let kind: Kind
        let pixels: [UInt32]
    }

    // No Swift Hasher here: a saved meadow must look identical across launches.
    static func hash(_ x: Int, _ y: Int, _ seed: UInt32 = 0) -> UInt32 {
        var n = UInt32(truncatingIfNeeded: x) &* 0x9e3779b1 ^ UInt32(truncatingIfNeeded: y) &* 0x85ebca6b ^ seed
        n ^= n >> 16
        n &*= 0x7feb352d
        n ^= n >> 15
        n &*= 0x846ca68b
        return n ^ (n >> 16)
    }

    /// Signed value noise. All samples in this rasterizer are non-negative.
    static func noise(_ x: Int, _ y: Int, _ span: Int, _ seed: UInt32) -> Double {
        let col = x / span, row = y / span
        let u = Double(x % span) / Double(span), v = Double(y % span) / Double(span)
        let a = Double(hash(col, row, seed) & 255), b = Double(hash(col + 1, row, seed) & 255)
        let c = Double(hash(col, row + 1, seed) & 255), d = Double(hash(col + 1, row + 1, seed) & 255)
        return ((a + (b-a)*u) * (1-v) + (c + (d-c)*u) * v) / 127.5 - 1
    }

    static func shade(_ color: UInt32, _ amount: Int) -> UInt32 {
        let r = UInt32(min(255, max(0, Int(color >> 16 & 255) + amount)))
        let g = UInt32(min(255, max(0, Int(color >> 8 & 255) + amount)))
        let b = UInt32(min(255, max(0, Int(color & 255) + amount / 2)))
        return 0xff000000 | r << 16 | g << 8 | b
    }

    static func mix(_ a: UInt32, _ b: UInt32, _ weight: Int) -> UInt32 {
        let t = UInt32(min(256, max(0, weight))), s = 256 - t
        let rb = ((a & 0xff00ff) * s + (b & 0xff00ff) * t) >> 8
        let green = ((a & 0xff00) * s + (b & 0xff00) * t) >> 8
        return 0xff000000 | (rb & 0xff00ff) | (green & 0xff00)
    }

    private static func sample(_ map: JadeMap, _ textures: Textures, _ x: Int, _ y: Int) -> Sample? {
        let cell = JadeCell(min(map.columns-1, max(x, 0)), min(map.rows-1, max(y, 0)))
        let surface = map[cell].surface
        let id = surface.contains("_bridge") || surface == "stepping" ? "water" : surface
        guard let faces = textures.samples[id], !faces.isEmpty else { return nil }
        let kind: Kind
        if grasses.contains(id) { kind = .grass }
        else if water.contains(id) { kind = .river }
        else { kind = id == "soil" ? .soil : .path }
        let meadow = map.meadow
        let roll = hash(x, y, kind == .grass ? meadow.seed : 1987)
        var frame = Int(roll) % faces.count
        if kind == .grass {
            let band = faces.count / 3
            let cluster = noise(cell.x, cell.y, 3, meadow.seed ^ 225)
            let base: Int
            switch meadow.growth {
            case .short: base = 0
            case .natural: base = cluster < -0.35 ? 0 : cluster > 0.33 ? 2 : 1
            case .lush: base = cluster < -0.42 ? 0 : cluster < -0.14 ? 1 : 2
            }
            if band > 0 { frame = base * band + Int(roll) % band }
        }
        return Sample(id: id, kind: kind, pixels: faces[frame])
    }

    /// Recover the slope of a painted trail from the runs either side of
    /// this cell. A one-in-three incline now moves eight pixels per column
    /// instead of staying level for two tiles and jumping 24 pixels on the third.
    private struct Trail {
        let vertical: Bool
        let low, high, lowSlope, highSlope: Double

        init?(_ map: JadeMap, _ x: Int, _ y: Int, vertical: Bool) {
            func run(_ along: Int) -> ClosedRange<Int>? {
                var start = 4, end = -3
                for cross in -2...3 {
                    let col = min(map.columns - 1, max(0, x + (vertical ? cross : along)))
                    let row = min(map.rows - 1, max(0, y + (vertical ? along : cross)))
                    if trails.contains(map[JadeCell(col, row)].surface) {
                        // Separate ribbons, junctions and sharp bends use the
                        // local marching contour so we don't bridge across gaps.
                        if end != -3 && cross != end + 1 { return nil }
                        start = min(start, cross)
                        end = cross
                    }
                }
                return start <= end ? start...end : nil
            }
            guard let a = run(-1), let b = run(0), let c = run(1), let d = run(2) else { return nil }
            func gentle(_ u: Int, _ v: Int, _ w: Int, _ z: Int) -> Bool {
                max(abs(u-v), abs(v-w), abs(w-z)) <= 1 && abs(u-z) == abs(u-v) + abs(v-w) + abs(w-z)
            }
            guard gentle(a.lowerBound, b.lowerBound, c.lowerBound, d.lowerBound),
                  gentle(a.upperBound, b.upperBound, c.upperBound, d.upperBound) else { return nil }
            self.vertical = vertical
            low = Double(a.lowerBound + b.lowerBound + c.lowerBound) / 3 - 0.5
            high = Double(a.upperBound + b.upperBound + c.upperBound) / 3 + 0.5
            lowSlope = Double(d.lowerBound - a.lowerBound) / 3
            highSlope = Double(d.upperBound - a.upperBound) / 3
        }

        func distance(_ u: Double, _ v: Double) -> Double {
            let t = vertical ? v : u, s = vertical ? u : v
            let fromLow = s - (low + t * lowSlope)
            let fromHigh = high + t * highSlope - s
            return min(fromLow, fromHigh) * Double(jadeUnit)
        }
    }

    /// One marching-squares quadrant, shared by four tile centres.
    private struct Field {
        let a, b, c, d: Sample
        let river, path, deep, soil: Int
        let trail: Trail?
        let shallowTile, deepTile: Sample?
        let uniform: Bool

        init(_ a: Sample, _ b: Sample, _ c: Sample, _ d: Sample, _ map: JadeMap, _ x: Int, _ y: Int) {
            self.a = a; self.b = b; self.c = c; self.d = d
            func bits(_ kind: Kind) -> Int {
                (a.kind == kind ? 1 : 0) | (b.kind == kind ? 2 : 0) |
                    (c.kind == kind ? 4 : 0) | (d.kind == kind ? 8 : 0)
            }
            river = bits(.river)
            path = bits(.path)
            soil = bits(.soil)
            if path != 0 && path != 15 && river == 0 {
                trail = Trail(map, x, y, vertical: false) ?? Trail(map, x, y, vertical: true)
            } else {
                trail = nil
            }
            deep = (a.id == "deep_water" ? 1 : 0) | (b.id == "deep_water" ? 2 : 0) |
                (c.id == "deep_water" ? 4 : 0) | (d.id == "deep_water" ? 8 : 0)
            if deep != 0 && deep != river {
                shallowTile = [a,b,c,d].first { $0.id == "water" }
                deepTile = [a,b,c,d].first { $0.id == "deep_water" }
            } else {
                shallowTile = nil
                deepTile = nil
            }
            uniform = a.id == b.id && a.id == c.id && a.id == d.id
        }

        func distance(_ mask: Int, _ u: Double, _ v: Double) -> Double {
            if mask == 6 || mask == 9 {
                // A bilinear saddle pinches a one-cell diagonal into beads.
                // Measure against the segment joining the opposite corners;
                // the extra width tapers to zero on the four shared seams.
                let across = mask == 9 ? abs(u-v) : abs(u+v-1)
                let swell = 0.36 * (1-abs(2*u-1)) * (1-abs(2*v-1))
                return (0.5 - across + swell) * Double(jadeUnit)
            }
            let top = (mask & 1 == 0 ? 0 : 1-u) + (mask & 2 == 0 ? 0 : u)
            let bottom = (mask & 4 == 0 ? 0 : 1-u) + (mask & 8 == 0 ? 0 : u)
            return (top + (bottom-top)*v - 0.5) * Double(jadeUnit)
        }

        // Quarter circles meet a straight row tangentially. Two diagonally
        // touching plots keep their own corners instead of forming a road.
        func plot(_ u: Double, _ v: Double) -> (depth: Double, slope: Double) {
            func corner(_ x: Double, _ y: Double, _ sign: Double = 1) -> (Double, Double) {
                let dx = x-u, dy = y-v
                let radius = (dx*dx + dy*dy).squareRoot()
                return (sign * (0.5 - radius) * Double(jadeUnit), sign * dy / max(radius, 0.001))
            }
            switch soil {
            case 1, 14: return corner(0, 0, soil == 1 ? 1 : -1)
            case 2, 13: return corner(1, 0, soil == 2 ? 1 : -1)
            case 4, 11: return corner(0, 1, soil == 4 ? 1 : -1)
            case 8, 7: return corner(1, 1, soil == 8 ? 1 : -1)
            case 6: return u > v ? corner(1, 0) : corner(0, 1)
            case 9: return u+v < 1 ? corner(0, 0) : corner(1, 1)
            default: return (distance(soil, u, v), soil == 12 ? 1 : soil == 3 ? -1 : 0)
            }
        }

        func material(_ kind: Kind, _ u: Double, _ v: Double, _ fallback: Sample) -> Sample {
            var best = fallback, weight = -1.0
            if a.kind == kind { best = a; weight = (1-u)*(1-v) }
            if b.kind == kind && u*(1-v) > weight { best = b; weight = u*(1-v) }
            if c.kind == kind && (1-u)*v > weight { best = c; weight = (1-u)*v }
            if d.kind == kind && u*v > weight { best = d }
            return best
        }

        func texel(_ x: Int, _ y: Int, _ local: Int, _ centre: Sample) -> UInt32 {
            let mottling = noise(x, y, 38, 217) * 15 + noise(x, y, 9, 337) * 8
            let tone = Int(mottling / 3) * 3
            if uniform { return shade(centre.pixels[local], tone) }

            let half = jadeUnit / 2
            let u = (Double((x + half) % jadeUnit) + 0.5) / Double(jadeUnit)
            let v = (Double((y + half) % jadeUnit) + 0.5) / Double(jadeUnit)
            let grain = hash(x, y)
            let drift = noise(x, y, 19, 853) * 3.6 + noise(x, y, 5, 101) * 1.6
            let jitter = Double(Int(grain & 7) - 3) * 0.36
            let dx = u + drift * 0.04, dy = v + noise(x, y, 12, 723) * 0.12
            var coast = -24.0
            if river != 0 {
                coast = distance(river, u, v) + drift * 0.76 + jitter * 0.32 + 1.5
                if coast >= 0 {
                    var stream = material(.river, dx, dy, centre).pixels[local]
                    if let shallowTile, let deepTile {
                        let depth = distance(deep, u, v) + drift * 0.65
                        stream = mix(shallowTile.pixels[local], deepTile.pixels[local], 128 + Int(depth * 13))
                    }
                    if river == 15 { return shade(stream, tone) }
                    let slope = (distance(river, u, 1) - distance(river, u, 0)) / Double(jadeUnit)
                    return bank(x, y, distance: coast, slope: slope, stream: shade(stream, tone), grain: grain)
                }
            }
            // If a plot runs all the way to the water, the bank above is
            // already its edge. Don't invent a strip of grass in between.
            if (soil | river) == 15 {
                let earth = material(.soil, dx, dy, centre).pixels[local]
                return shade(earth, tone + (coast > -2 ? -21 : 0))
            }
            let edge = path == 0 ? -24 : (trail?.distance(u, v) ?? distance(path, u, v)) + drift + jitter - 0.7
            let hasGrass = (path | river | soil) != 15
            let kind: Kind = edge >= 0 || !hasGrass ? .path : .grass
            let chosen = material(kind, dx, dy, centre)
            var color = chosen.pixels[local]
            if path != 0 && hasGrass && abs(edge) < 4.5 {
                // Broken tufts on the shoulder, ochre crumbs and worn patches
                // in the grass. No hard unbroken one-pixel outline.
                let blade = hash(x, y / 3, 11)
                if edge >= 0 && edge < 2.5 && blade % 4 == 0 {
                    color = shade(material(.grass, dx, dy, centre).pixels[local], 9)
                } else {
                    let other = material(kind == .grass ? .path : .grass, dx, dy, centre)
                    let wear = Int((4.5 - abs(edge)) * 20) + Int(grain >> 8 & 31)
                    color = mix(color, other.pixels[local], wear)
                }
            }
            if soil != 0 {
                let contour = plot(u, v)
                let depth = contour.depth + 0.7 + drift * 0.87 + jitter * 0.38
                if depth > -4 {
                    let earth = material(.soil, dx, dy, centre).pixels[local]
                    color = plotEdge(x, y, depth, contour.slope, earth, color, grass: kind == .grass, grain: grain)
                }
            }
            if coast > -2 { color = shade(color, coast > -1 ? -23 : 11) }
            return shade(color, tone)
        }
    }

    private static func plotEdge(_ x: Int, _ y: Int, _ depth: Double, _ slope: Double,
                                 _ soil: UInt32, _ outside: UInt32, grass: Bool, grain: UInt32) -> UInt32 {
        if depth > 7 { return soil }
        let clod = hash(x / 3, y / 2, 593)
        let clay = shade(0xffaa683b, Int(clod % 31) - 15)
        if depth < -1 {
            // Loosened crumbs beyond the lip, clustered in pairs.
            if clod % 10 == 0 && grain % 3 != 0 {
                return grain % 5 == 0 ? 0xffdb9b58 : clay
            }
            return mix(outside, clay, Int((depth + 4) * 17))
        }
        // Short grass overhangs the cut. Show more roots and dark earth
        // along the far side, and catch sunlight on the near side.
        let roots = hash(x / 4, y / 5, 233)
        let tuft = grass && roots % 3 == 0
        let fringe = tuft ? Double(hash(x, y / 6, 723) % 4) : 0
        if depth < fringe {
            let light = slope < 0 ? 26 : 9
            return shade(outside, depth < fringe - 0.75 ? light : -38)
        }
        let lip = 2.1 + slope * 1.5 + Double(clod % 4) * 0.29
        if depth < lip {
            if depth < fringe + 0.95 { return mix(clay, 0xff58392c, slope > 0 ? 213 : 110) }
            return shade(clay, depth > lip - 0.85 ? -44 : clod % 3 == 0 ? 14 : -8)
        }
        let rim = shade(clay, grain % 7 == 0 ? 32 : slope < 0 ? 17 : 2)
        return mix(rim, soil, Int((depth - lip) * 97))
    }

    private static func bank(_ x: Int, _ y: Int, distance d: Double, slope: Double,
                             stream: UInt32, grain: UInt32) -> UInt32 {
        // More of the rock face is visible looking at the far bank. Layer
        // grass roots, facets, wet stone, foam and submerged shadow in order.
        let face = 3.8 + max(-0.6, slope) * 6.1 + noise(x, y, 8, 16) * 1.1
        let wet = d - face
        if d < 0.95 { return grain % 3 == 1 ? 0xff8c814c : 0xff615340 }
        if wet < 0 {
            let j = x + (y / 6) * 3 + Int(noise(x, y, 4, 86) * 2)
            let k = y + Int(noise(x, y, 6, 50) * 3)
            let grain = hash(j / 6, k / 6, 318)
            let seam = j % 6 == 0 || k % 6 == 0
            let facet = Int(grain % 27) - 13 + (j % 6 == 1 ? 14 : 0)
            let color: UInt32 = wet > -1.1 ? 0xff54434b : seam ? 0xff765342 : d < 2.3 ? 0xffb88a52 : 0xff996542
            return shade(color, facet)
        }
        if wet < 1.15 { return grain % 5 == 0 ? 0xff77a7a2 : 0xffc7e1c4 }
        if wet < 2.1 { return 0xff548a8f }
        if wet < 8.5 {
            let shadow = min((8.5-wet)*34, (13.5-d)*56)
            return mix(stream, 0xff22425d, Int(shadow))
        }
        return stream
    }

    /// `buffer` is the cache's private, unscaled bitmap. Fill its flat bits
    /// once, before compositing floors, bridges and authored elevation on top.
    static func paint(_ map: JadeMap, _ textures: Textures, _ rect: CGRect, _ buffer: CGContext) {
        guard let data = buffer.data else { return }
        let pixels = data.assumingMemoryBound(to: UInt32.self)
        let stride = buffer.bytesPerRow / 4, half = jadeUnit / 2
        let origin = JadeCell(at: rect.origin)
        for row in 0..<(buffer.height / jadeUnit) {
            for col in 0..<(buffer.width / jadeUnit) {
                let x = origin.x + col, y = origin.y + row
                guard organic.contains(map[JadeCell(x, y)].surface),
                      let centre = sample(map, textures, x, y) else { continue }
                func source(_ dx: Int, _ dy: Int) -> Sample {
                    sample(map, textures, x+dx, y+dy) ?? centre
                }
                let n = source(0,-1), e = source(1,0), s = source(0,1), w = source(-1,0)
                let fields = [Field(source(-1,-1), n, w, centre, map, x-1, y-1),
                              Field(n, source(1,-1), centre, e, map, x, y-1),
                              Field(w, centre, source(-1,1), s, map, x-1, y),
                              Field(centre, e, s, source(1,1), map, x, y)]
                for py in 0..<jadeUnit {
                    let start = (row * jadeUnit + py) * stride + col * jadeUnit
                    for px in 0..<jadeUnit {
                        let field = fields[(py / half)*2 + px / half]
                        pixels[start + px] = field.texel(x*jadeUnit+px, y*jadeUnit+py, py*jadeUnit+px, centre)
                    }
                }
            }
        }
    }
}
