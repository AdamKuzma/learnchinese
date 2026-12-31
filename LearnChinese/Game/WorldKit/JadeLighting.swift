import CoreGraphics
import Foundation

/// A small software lighting pass shared by AppKit, SwiftUI and headless
/// renders. Work in map pixels, not Retina pixels. Surface colour and incident
/// light stay separate until the final pass, so dark wood stays dark under a lamp.
enum JadeLighting {
    typealias Sprite = (object: JadeObject, image: CGImage, rect: CGRect, bend: CGFloat)

    private static func sun(_ time: JadeTime) -> (dx: CGFloat, dy: CGFloat, opacity: CGFloat) {
        switch time {
        case .morning: (0.69, 0.38, 0.32)
        case .midday: (0.14, 0.17, 0.20)
        case .golden: (-0.87, 0.44, 0.41)
        case .night: (-0.28, 0.25, 0.38)
        }
    }

    static func shadows(_ sprites: [Sprite], in ctx: CGContext, sky: JadeDaylight, visible: CGRect, lamps: [Emitter]) {
        let a = sun(sky.from), b = sun(sky.to)
        let night = sky.night
        // The silhouette is projected sideways and down onto the ground,
        // with the same frame, mirror and foot anchor as the standing sprite.
        // Composite the shadows together to avoid double-dark modular seams.
        ctx.saveGState()
        ctx.setAlpha(a.opacity + (b.opacity - a.opacity) * sky.blend)
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        ctx.setFillColor(red: (37 - 29*night)/255, green: (33 - 19*night)/255, blue: (63 - 31*night)/255, alpha: 1)
        for (object, image, rect, bend) in sprites {
            guard !object.block.isEmpty, object.layer != .ground, rect.height >= 12,
                  rect.insetBy(dx: -rect.height, dy: -rect.height * 0.5).intersects(visible) else { continue }
            let factor: CGFloat = object.layer == .furniture ? 0.42 : 1
            var dx = a.dx + (b.dx - a.dx) * sky.blend
            var dy = a.dy + (b.dy - a.dy) * sky.blend
            if night > 0 && object.light == nil {
                // Blend nearby lights, not just the closest bulb: double
                // lanterns should cast one stable shadow between them.
                var energy: CGFloat = 0, vx: CGFloat = 0, vy: CGFloat = 0
                for lamp in lamps {
                    let x = (rect.midX - lamp.floor.x) / lamp.radius
                    let y = (rect.maxY - lamp.floor.y) / (lamp.radius * 0.70)
                    let falloff = 1 - x*x - y*y
                    guard falloff > 0 else { continue }
                    let weight = lamp.strength * falloff * falloff
                    energy += weight
                    vx += x * weight
                    vy += y * weight
                }
                if energy > 0 {
                    let blend = min(1, energy * 2) * night
                    dx += (vx / energy - dx) * blend
                    dy += (vy / energy * 0.45 - dy) * blend
                    if abs(dy) < 0.07 { dy = dy < 0 ? -0.07 : 0.07 }
                }
            }
            ctx.saveGState()
            ctx.translateBy(x: rect.midX, y: rect.maxY - 2)
            ctx.concatenate(CGAffineTransform(a: object.flipped ? -1 : 1, b: 0,
                                              c: dx * factor + bend / rect.height, d: dy * factor, tx: 0, ty: 0))
            let projected = CGRect(x: -rect.width/2, y: 0, width: rect.width, height: rect.height)
            ctx.clip(to: projected, mask: image)
            ctx.fill(projected)
            ctx.restoreGState()
        }
        ctx.endTransparencyLayer()
        ctx.restoreGState()
    }

    struct Emitter {
        let point: CGPoint
        let floor: CGPoint
        let light: JadeLight
        let strength: CGFloat
        let core: CGFloat
        let radius: CGFloat

        init(_ object: JadeObject, _ asset: JadeAsset, _ light: JadeLight, _ offset: CGFloat, _ seconds: Double) {
            self.light = light
            let id = asset.libraryID
            let flame = id.contains("fire") || id.contains("candle") || id.contains("brazier")
            let flicker = flame ? 0.94 + 0.04 * sin(seconds * 12) + 0.02 * cos(seconds * 23) : 1
            let share = id == "s_lantern_post_double" ? 0.73 : id == "s_lantern_string" ? 0.61 : 1.0
            strength = min(1, max(0, light.intensity)) * flicker * share
            radius = min(500, max(1, light.radius))
            let h = CGFloat(asset.height)
            let rise: CGFloat
            switch id {
            case "s_lantern_post", "s_lantern_post_double": rise = h - 20
            case "s_streetlight", "s_lamp_stone", "s_lamp_path": rise = h - 11
            case "a_lantern": rise = h - 22
            case "i_fireplace": rise = 13
            default: rise = h * 0.53
            }
            let x = object.point.x + (object.flipped ? -offset : offset)
            point = CGPoint(x: x, y: object.point.y - rise)
            floor = CGPoint(x: x, y: object.point.y + 2)
            core = min(radius * 0.4, id.hasSuffix("_lit") ? 20 : 12)
        }
    }

    static func render(_ sky: JadeDaylight, in ctx: CGContext, rect: CGRect, art: JadeArt, seconds: Double,
                       lamps: [JadeObject], player: JadeWalker?, ambient: Double, scene: (CGContext, [Emitter]) -> Void) {
        let night = sky.night
        var emitters: [Emitter] = []
        for obj in lamps {
            guard var light = obj.light, !light.night || night > 0,
                  light.intensity > 0, let asset = art.entries[obj.asset] else { continue }
            if light.night { light.intensity *= night }
            let offsets: [CGFloat]
            switch asset.id {
            case "s_lantern_post": offsets = [-16]
            case "s_lantern_post_double": offsets = [-16, 16]
            case "s_lantern_string": offsets = [-25, 0, 24]
            default: offsets = [0]
            }
            for x in offsets {
                let source = Emitter(obj, asset, light, x, seconds)
                if rect.insetBy(dx: -source.radius, dy: -source.radius).intersects(obj.bounds(asset)) {
                    emitters.append(source)
                }
            }
        }
        if sky.from == .midday && sky.to == .midday && ambient == 0 {
            scene(ctx, emitters)
        } else {
            // Bound memory even when fitting an entire 160×160 map to a laptop.
            let scale = min(1, sqrt(1_200_000 / (rect.width * rect.height)))
            let width = Int(ceil(rect.width * scale)), height = Int(ceil(rect.height * scale))
            func buffer() -> CGContext? {
                let buffer = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                       bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                       bitmapInfo: JadeGround.bitmapInfo)
                buffer?.interpolationQuality = .none
                buffer?.setShouldAntialias(false)
                buffer?.scaleBy(x: CGFloat(width) / rect.width, y: -CGFloat(height) / rect.height)
                buffer?.translateBy(x: -rect.minX, y: -rect.maxY)
                return buffer
            }
            guard let surface = buffer(), let irradiance = buffer() else { scene(ctx, emitters); return }
            scene(surface, emitters)
            irradiance.setBlendMode(.plusLighter)
            for source in emitters {
                let softness = min(1, max(0, source.light.softness))
                let power = source.strength * (0.30 + 0.70 * night)
                let radius = source.radius
                // An elliptical pool at the feet, a higher, smaller source
                // on the lantern itself. Both are in world coordinates.
                pool(irradiance, at: source.floor, radius: radius, aspect: 0.70,
                     color: source.light.color, power: power * 0.83, softness: softness)
                pool(irradiance, at: source.point, radius: radius * 0.68, aspect: 1,
                     color: source.light.color, power: power, softness: softness)
            }
            if let player, night > 0 {
                pool(irradiance, at: CGPoint(x: player.point.x, y: player.point.y - 15),
                     radius: 49, aspect: 0.88, color: "b7d0ff", power: 0.53 * night, softness: 0.92)
            }
            shade(surface, irradiance, sky, rect, ambient)
            if let lit = surface.makeImage() { ctx.jadeImage(lit, in: rect) }
        }
        // Bloom is deliberately confined to the bulbs and panes. A soft halo
        // alone cannot illuminate the road or reveal an unlit texture.
        ctx.saveGState()
        ctx.setBlendMode(.screen)
        for source in emitters {
            let power = source.strength * (0.27 + 0.59 * night)
            pool(ctx, at: source.point, radius: source.core * 1.9, aspect: 1,
                 color: source.light.color, power: 0.48 * power, softness: 0.9)
            pool(ctx, at: source.point, radius: source.core, aspect: 1,
                 color: source.light.color, power: power, softness: 0.75)
        }
        ctx.restoreGState()
    }

    private static func pool(_ ctx: CGContext, at point: CGPoint, radius: CGFloat, aspect: CGFloat,
                             color: String, power: CGFloat, softness: CGFloat) {
        let colors = [1.0, 0.62, 0.17, 0].map { JadeRenderer.color(color, alpha: $0 * power) } as CFArray
        let stops: [CGFloat] = [0, 0.74 - softness * 0.44, 0.95 - softness * 0.25, 1]
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: stops) else { return }
        ctx.saveGState()
        ctx.translateBy(x: point.x, y: point.y)
        ctx.scaleBy(x: 1, y: aspect)
        ctx.drawRadialGradient(gradient, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: radius, options: [])
        ctx.restoreGState()
    }

    private static func response(_ time: JadeTime, _ sun: Int, _ r: Int, _ g: Int, _ b: Int,
                                 _ value: Int) -> (Int, Int, Int) {
        switch time {
        case .midday: return (r, g, b)
        case .night:
            let moon = 141 + sun
            // Only bright painted details catch silver light.
            let glint = (max(0, value - 165) * max(0, sun + 22)) >> 7
            return ((((r * 22 + value * 20) * moon) >> 15) + glint / 2,
                    (((g * 40 + value * 27) * moon) >> 15) + glint,
                    (((b * 78 + value * 66) * moon) >> 15) + glint)
        case .golden:
            return ((r * (252 + sun) + value * 26) >> 8,
                    (g * (203 + sun) + value * 22) >> 8,
                    (b * (171 + sun) + (255 - value) * 35) >> 8)
        case .morning:
            return ((r * (238 + sun) + value * 24 + 2100) >> 8,
                    (g * (233 + sun) + value * 21 + 2200) >> 8,
                    (b * (211 + sun) + (255 - value) * 27 + 2200) >> 8)
        }
    }

    /// Per-texel diffuse response. The sky lifts blue in the shadows, the
    /// low sun warms highlights, and moonlight mostly preserves luminance.
    /// A world-anchored lookup provides irregular shafts of sunlight; no
    /// screen-relative vignette or tint follows the camera around.
    private static func shade(_ surface: CGContext, _ lights: CGContext, _ daylight: JadeDaylight, _ rect: CGRect,
                              _ ambient: Double) {
        guard let pixels = surface.data?.assumingMemoryBound(to: UInt32.self),
              let light = lights.data?.assumingMemoryBound(to: UInt32.self) else { return }
        let width = surface.width, height = surface.height
        let dx = rect.width / Double(width), dy = rect.height / Double(height)
        func beams(_ time: JadeTime) -> (direction: Double, start: Double, values: [Int]) {
            let direction = time == .golden ? 1.26 : -1.08
            let start = floor(rect.minX + min(rect.minY * direction, rect.maxY * direction)) - 2
            let length = Int(rect.width + rect.height * abs(direction)) + 6
            let values = (0..<length).map { i -> Int in
                let p = Double(i) + start
                let beam = 0.53 * sin(p * 0.019) + 0.32 * cos(p * 0.043) + 0.15 * sin(p * 0.097)
                return Int(beam * (time == .night ? 32 : 18))
            }
            return (direction, start, values)
        }
        let mix = Int((daylight.blend * 256).rounded())
        // Diffuse room light acts on material colour, not a white overlay.
        // Recover more of the warm tones lost to moonlight than at noon.
        let fill = min(1, max(0, ambient))
        let redFill = Int(fill * (68 + 141 * daylight.night))
        let greenFill = Int(fill * (60 + 109 * daylight.night))
        let blueFill = Int(fill * (48 + 51 * daylight.night))
        let first = beams(daylight.from), second = mix == 0 ? first : beams(daylight.to)
        for y in 0..<height {
            let worldY = rect.minY + Double(y) * dy
            let base = rect.minX + worldY * first.direction - first.start
            let other = rect.minX + worldY * second.direction - second.start
            for x in 0..<width {
                let i = y * width + x
                let albedo = pixels[i]
                let alpha = Int(albedo >> 24)
                if alpha == 0 { continue }
                let r = Int(albedo >> 16 & 255), g = Int(albedo >> 8 & 255), b = Int(albedo & 255)
                let value = (r + 2*g + b) >> 2
                let offset = Double(x) * dx
                let sun = first.values[Int(base + offset)]
                var (red, green, blue) = response(daylight.from, sun, r, g, b, value)
                if mix > 0 {
                    let next = response(daylight.to, second.values[Int(other + offset)], r, g, b, value)
                    red += ((next.0 - red) * mix) >> 8
                    green += ((next.1 - green) * mix) >> 8
                    blue += ((next.2 - blue) * mix) >> 8
                }
                red += (r * redFill) >> 8
                green += (g * greenFill) >> 8
                blue += (b * blueFill) >> 8
                let energy = light[i]
                if energy != 0 {
                    red += (r + 14) * Int(energy >> 16 & 255) / 229
                    green += (g + 10) * Int(energy >> 8 & 255) / 238
                    blue += b * Int(energy & 255) / 326
                }
                let cr = UInt32(min(alpha, red)), cg = UInt32(min(alpha, green)), cb = UInt32(min(alpha, blue))
                pixels[i] = (albedo & 0xff000000) | (cr << 16) | (cg << 8) | cb
            }
        }
    }
}
