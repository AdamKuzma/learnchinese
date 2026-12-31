import CoreGraphics
import Foundation

/// A contour is traced once per terrain patch, in map pixels. Its front edge
/// exposes the rock below the turf, while the back and sides show a narrow rim.
/// The halo includes cliffs whose *tops* are in the previous cache patch.
enum JadeRelief {
    private static let drops = [0, 17, 26, 34, 40, 46, 51, 56, 61]
    private static let lip = 6
    private static let halo = drops[8] + 6
    static let samplingRadius = halo / jadeUnit + 2

    private static func exposed(_ upper: JadeTile, _ lower: JadeTile) -> Bool {
        let delta = upper.height-lower.height
        return delta > 0 && (delta > 1 || !(upper.ramp || lower.ramp))
    }

    /// Logical bounds ignore the small decorative chips, grass and shadows.
    /// Keep the playable feet off vertical faces, including tall drops that
    /// extend into the next row. Stairs interrupt a single level, not a cliff.
    static func faceAbove(_ cell: JadeCell, in map: JadeMap) -> Int {
        let tile = map[cell]
        for step in 1...samplingRadius {
            if cell.y < step { break }
            let above = map[JadeCell(cell.x, cell.y-step)]
            if above.height != tile.height {
                guard exposed(above, tile) else { break }
                return min(jadeUnit, max(0, drops[above.height-tile.height] - lip - (step-1)*jadeUnit))
            }
            if above.ramp || tile.ramp { break }
        }
        return 0
    }

    static func lipBelow(_ cell: JadeCell, in map: JadeMap) -> Int {
        let below = JadeCell(cell.x, cell.y+1)
        return map.contains(below) && exposed(map[cell], map[below]) ? lip : 0
    }

    private struct Material {
        let rock: [UInt32]   // fissure, shade, middle, bevel, light
        let cap: UInt32
        let turf: Bool

        init(_ surface: String) {
            turf = JadeGround.grasses.contains(surface)
            switch surface {
            case "stone", "gravel", "flag", "cliff", "tile", "jade_tile", "stone_bridge", "stone_bridge_h":
                rock = [0xff393644, 0xff515061, 0xff70717b, 0xff969798, 0xffc3c1af]
                cap = 0xffb8b3a6
            case "sand", "dry", "path":
                rock = [0xff674340, 0xff975d43, 0xffbb804f, 0xffd69f61, 0xffffd58b]
                cap = surface == "dry" ? 0xffc4bc72 : 0xffebc688
            case "brick", "soil", "dirt":
                rock = [0xff492e39, 0xff743f38, 0xff9d5540, 0xffbe724c, 0xffe2a261]
                cap = surface == "soil" ? 0xff996039 : 0xffbc805e
            case "water", "deep_water":
                rock = [0xff25394a, 0xff345261, 0xff46727a, 0xff65a2a1, 0xffa2d3bb]
                cap = 0xff7fc2b6
            default:
                rock = [0xff483440, 0xff6a4540, 0xff926044, 0xffb57d50, 0xffd9a760]
                switch surface {
                case "moss": cap = 0xff71975d
                case "clover": cap = 0xff81aa69
                case "sage": cap = 0xff96af83
                case "lawn": cap = 0xffa6c875
                default: cap = turf ? 0xffa3ba68 : 0xffbe925e
                }
            }
        }

        /// Chipped, offset slabs. The nearest two irregular stone centres
        /// give a bevel and crack without repeating a fixed brick pattern.
        func facet(_ x: Int, _ y: Int, _ depth: Int, _ height: Int) -> UInt32 {
            let warp = JadeGround.noise(x, y, 5, 137)
            let u = Double(x) + warp * 1.8 + Double(y) * 0.14
            let v = Double(y) * 1.50 + JadeGround.noise(x, y, 11, 271) * 3 + warp
            let col = Int(u / 16), row = Int(v / 16)
            var first = Double.infinity, second = first, face = 0.0
            var key: UInt32 = 0
            for j in row-1...row+1 {
                for i in col-1...col+1 {
                    let roll = JadeGround.hash(i, j, 5791)
                    let dx = u - Double(i * 16 + 2 + Int(roll % 12))
                    let dy = v - Double(j * 16 + 2 + Int((roll >> 8) % 12))
                    let distance = max(abs(dx), abs(dy)) + 0.43 * min(abs(dx), abs(dy))
                    if distance < first {
                        second = first
                        first = distance
                        face = -dy - dx * 0.55
                        key = roll
                    } else if distance < second {
                        second = distance
                    }
                }
            }
            let bevel = second - first
            let grain = JadeGround.hash(x, y, 419)
            let light = Int(key >> 18 & 31) - 15 + (grain % 11 == 0 ? 11 : 0)
            let occlusion = depth <= 4 ? 18 : max(0, 36 - 4 * (height-depth))
            let tone: Int
            if bevel < 0.85 { tone = 1 }
            else if face > 5 && bevel < 3.5 { tone = 4 }
            else if face > 2.5 { tone = 3 }
            else if face < -5 { tone = 1 }
            else { tone = 2 }
            return JadeGround.shade(rock[tone], light - occlusion)
        }
    }

    /// Choose one original tile, never an interpolated *level*. Blending
    /// numeric heights would turn a single tall drop into many tiny steps.
    private static func contour(_ map: JadeMap, _ x: Int, _ y: Int) -> Int {
        let col = min(x / jadeUnit, map.columns-1), row = min(y / jadeUnit, map.rows-1)
        let half = jadeUnit / 2
        let dx = (x % jadeUnit) - half, dy = (y % jadeUnit) - half
        let i = row * map.columns + col
        let ix = min(map.columns-1, max(0, col + (dx < 0 ? -1 : 1))) - col
        let iy = (min(map.rows-1, max(0, row + (dy < 0 ? -1 : 1))) - row) * map.columns
        let h = map.tiles[i].height
        let across = map.tiles[i+ix].height, down = map.tiles[i+iy].height, corner = map.tiles[i+ix+iy].height
        if h == across && h == down && h == corner { return i }
        if map.tiles[i].ramp { return i }
        // Displace the world coordinate *before* measuring from the centre.
        // Both sides of a seam must warp in the same direction.
        let u = abs(Double(dx)+0.5 + JadeGround.noise(x, y, 9, 57) * 1.9) / Double(jadeUnit)
        let v = abs(Double(dy)+0.5 + JadeGround.noise(x, y, 12, 78) * 2.3) / Double(jadeUnit)
        if (across != h && down != h && across != down) ||
            (corner != h && ((across != h && corner != across) || (down != h && corner != down))) {
            return i + (u > 0.5 ? ix : 0) + (v > 0.5 ? iy : 0)
        }
        var score = (1-u)*(1-v)
        if across == h { score += u*(1-v) }
        if down == h { score += (1-u)*v }
        if corner == h { score += u*v }
        if score >= 0.5 { return i }
        let target = u > v ? (across == h ? i+iy : i+ix) : (down == h ? i+ix : i+iy)
        return map.tiles[target].ramp ? i : target
    }

    static func paint(_ map: JadeMap, _ rect: CGRect, _ buffer: CGContext) {
        let ox = Int(rect.minX), oy = Int(rect.minY)
        let minX = max(0, ox-18), minY = max(0, oy-halo)
        let maxX = min(Int(map.bounds.maxX), Int(rect.maxX)+18)
        let maxY = min(Int(map.bounds.maxY), Int(rect.maxY)+24)
        let width = maxX-minX, height = maxY-minY
        let first = map.tiles[(minY / jadeUnit) * map.columns + minX / jadeUnit].height
        let cols = max(0, minX/jadeUnit-1)...min(map.columns-1, maxX/jadeUnit+1)
        let rows = max(0, minY/jadeUnit-1)...min(map.rows-1, maxY/jadeUnit+1)
        guard rows.contains(where: { y in cols.contains { map.tiles[y*map.columns+$0].height != first } }),
              let data = buffer.data else { return }
        let pixels = data.assumingMemoryBound(to: UInt32.self)
        let stride = buffer.bytesPerRow / 4
        var samples = [Int](repeating: 0, count: width*height)
        var levels = [UInt8](repeating: 0, count: samples.count)
        for y in minY..<maxY {
            for x in minX..<maxX {
                let i = (y-minY)*width+x-minX
                samples[i] = contour(map, x, y)
                levels[i] = UInt8(map.tiles[samples[i]].height)
            }
        }
        func put(_ x: Int, _ y: Int, _ color: UInt32, _ opacity: Int = 256) {
            guard x >= ox, x-ox < buffer.width, y >= oy, y-oy < buffer.height else { return }
            let i = (y-oy)*stride+x-ox
            pixels[i] = opacity == 256 ? color : JadeGround.mix(pixels[i], color, opacity)
        }
        // Narrow returns at the sides and the far edge. Blend contact
        // shadows onto the actual underlying grass, rock or river texture.
        for y in minY..<maxY {
            for x in minX..<maxX {
                let i = (y-minY)*width+x-minX
                guard levels[i] > 0 else { continue }
                func rim(_ step: Int, _ dx: Int, _ dy: Int) {
                    guard levels[i] > levels[i+step] else { return }
                    let top = map.tiles[samples[i]]
                    let bottom = map.tiles[samples[i+step]]
                    guard exposed(top, bottom) else { return }
                    let rock = Material(top.surface)
                    let seed = JadeGround.hash(x/3, y/3, 473)
                    let drop = top.height - bottom.height
                    let inset = (dy == 0 ? 5 + drop : 2 + drop/2) + Int(seed%2)
                    let overhang = rock.turf ? 1 + Int((seed >> 8) % 3) : 0
                    put(x, y, JadeGround.shade(rock.cap, 17), 162)
                    for k in 1...inset+4 {
                        let j = i+step*k
                        guard samples.indices.contains(j), x+dx*k >= minX, x+dx*k < maxX,
                              levels[j] < levels[i] else { break }
                        let px = x+dx*k, py = y+dy*k
                        if k >= inset {
                            put(px, py, rock.rock[0], k == inset ? 220 : (inset+5-k)*25)
                        } else if k <= overhang {
                            put(px, py, JadeGround.shade(rock.cap, -20*k))
                        } else {
                            let face = rock.facet(px, py, k+4, inset+7)
                            put(px, py, JadeGround.shade(face, dx < 0 ? 9 : -15))
                        }
                    }
                }
                if x > minX { rim(-1, -1, 0) }
                if x+1 < maxX { rim(1, 1, 0) }
                if y > minY { rim(-width, 0, -1) }
            }
        }

        for x in ox..<ox+buffer.width {
            for y in minY..<(maxY-1) {
                let index = (y-minY)*width+x-minX
                guard levels[index] > levels[index+width] else { continue }
                let upper = map.tiles[samples[index]], lower = map.tiles[samples[index+width]]
                guard exposed(upper, lower) else { continue }
                // A ripple in a vertical silhouette can cross a column for a
                // pixel. It is a side bevel, not a south-facing rock column.
                let source = samples[index]
                if source / map.columns == samples[index+width] / map.columns {
                    let next = source + map.columns
                    if next >= map.tiles.count || map.tiles[next].height >= upper.height { continue }
                }
                let rock = Material(upper.surface)
                let wet = JadeGround.water.contains(lower.surface)
                let seed = JadeGround.hash(x/3, y/11, 174)
                let start = y + 1 - lip
                let reach = drops[upper.height-lower.height] + Int(seed%3)-1
                // Shorten the extrusion at the next terrace. Don't obscure
                // a second edge, a stair opening or a ridge across a ravine.
                var end = y+1
                while end < min(start+reach, maxY) {
                    let tile = map.tiles[samples[(end-minY)*width+x-minX]]
                    if tile.height != lower.height || (tile.ramp && !lower.ramp) { break }
                    end += 1
                }
                let fringe = rock.turf ? 1 + Int(seed >> 8 & 3) : 1
                let root = rock.turf && JadeGround.hash(x, 0, 129) % 11 == 0 ? 3 : 0
                let edge = JadeGround.shade(rock.cap, Int(seed % 21)-10)
                let vine = rock.turf && upper.surface != "dry" && JadeGround.noise(x, y, 16, 216) > 0.48
                let sprig = JadeGround.hash(x/2, y/13, 882)
                let length = vine ? min(end-start-3, 4 + Int(sprig % 10)) : 0
                put(x, start-1, JadeGround.shade(edge, 21), 169)
                for sy in start..<end {
                    let d = sy-start, remaining = end-sy
                    if d < fringe {
                        put(x, sy, JadeGround.shade(edge, d == 0 ? 0 : -17*d))
                    } else if d < length && (x % 2 == 0 || (d + Int(sprig % 3)) % 3 != 0) {
                        let leaf: UInt32 = (d + Int(sprig % 3)) % 3 == 1 ? 0xff94b64e : x % 2 == 1 ? 0xff407047 : 0xff5a8b40
                        put(x, sy, leaf)
                    } else if d <= fringe+root {
                        put(x, sy, rock.turf ? JadeGround.shade(edge, -78) : rock.rock[1])
                    } else if remaining == 1 {
                        put(x, sy, rock.rock[0])
                    } else {
                        let pixel = rock.facet(x, sy, d-fringe, end-start-fringe)
                        put(x, sy, pixel)
                    }
                }
                for k in 0..<5 where end+k < maxY {
                    let base = map.tiles[samples[(end+k-minY)*width+x-minX]]
                    if base.height != lower.height || base.ramp { break }
                    if wet && k == 0 {
                        put(x, end, 0xffc3e8cd, seed%4 == 0 ? 150 : 245)
                    } else if k < 2 && JadeGround.grasses.contains(base.surface) && seed%7 == 0 {
                        put(x, end+k, k == 0 ? 0xff93ac53 : 0xff657c41)
                    } else {
                        put(x, end+k, wet ? 0xff22425d : 0xff39283a, (5-k)*29)
                    }
                }
            }
        }
    }
}
