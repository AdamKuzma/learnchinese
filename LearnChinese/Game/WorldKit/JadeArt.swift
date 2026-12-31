import CoreGraphics
import Foundation
import ImageIO

/// Both targets use the same atlas, without relying on platform image names,
/// display scale, or an external file tree. Imported PNGs live in the document.
final class JadeArt {
    let builtins: [String: JadeAsset]
    let catalog: [JadeAsset]
    private(set) var entries: [String: JadeAsset]
    private(set) lazy var ground = JadeGround.Textures(art: self)
    private var sprites: [String: [CGImage]] = [:]
    private var imports: [JadeAsset] = []

    init(bundle: Bundle = .main) throws {
        guard let json = bundle.url(forResource: "JadeCatalog", withExtension: "json"),
              let png = bundle.url(forResource: "JadeAtlas", withExtension: "png"),
              let atlas = Self.decode(try Data(contentsOf: png)) else {
            throw JadeIssue("Can't load JadeAtlas.png and JadeCatalog.json from the application bundle.")
        }
        catalog = try JSONDecoder().decode([JadeAsset].self, from: Data(contentsOf: json))
        builtins = Dictionary(uniqueKeysWithValues: catalog.map { ($0.id, $0) })
        entries = builtins
        for asset in catalog {
            let frames = Self.crop(asset, from: atlas)
            guard frames.count == asset.frames.count, !frames.isEmpty else {
                throw JadeIssue("Missing atlas frame: \(asset.name).")
            }
            sprites[asset.id] = frames
        }
    }

    static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    private static func crop(_ asset: JadeAsset, from sheet: CGImage) -> [CGImage] {
        asset.frames.compactMap { f in
            sheet.cropping(to: CGRect(x: f[0], y: f[1], width: f[2], height: f[3]))
        }
    }

    func install(_ new: [JadeAsset]) {
        guard imports != new else { return }
        for asset in imports {
            entries[asset.id] = nil
            sprites[asset.id] = nil
        }
        imports = new
        for asset in new {
            guard let png = asset.png, let sheet = Self.decode(png) else { continue }
            entries[asset.id] = asset
            sprites[asset.id] = Self.crop(asset, from: sheet)
        }
    }

    func image(_ id: String, frame: Int = 0) -> CGImage? {
        guard let frames = sprites[id], !frames.isEmpty else { return nil }
        return frames[frame % frames.count]
    }

    func sprite(_ asset: JadeAsset, seconds: Double, seed: Int = 0, joins: Int = 0) -> CGImage? {
        if asset.join { return image(asset.id, frame: joins) }
        let frame = asset.fps > 0 ? Int(seconds * asset.fps) + seed : seed
        return image(asset.id, frame: frame)
    }

    /// Only foliage and suspended decorations respond to the weather.
    /// Fire, running water, characters and imported loops keep their own clock.
    func placedSprite(_ asset: JadeAsset, at point: CGPoint, seconds: Double, wind: JadeWind,
                      joins: Int = 0) -> (image: CGImage, bend: CGFloat)? {
        let plant = asset.layer == .nature && asset.id.hasPrefix("n_")
        let hanging = asset.id.hasPrefix("s_lantern_") || asset.id == "s_wish_rack" || asset.id == "s_clothesline"
        guard asset.frames.count > 1, asset.png == nil, !asset.join, plant || hanging else {
            let seed = Int(abs(point.x)) % 7
            return sprite(asset, seconds: seconds, seed: seed, joins: joins).map { ($0, 0) }
        }
        let key = JadeGround.hash(Int(point.x), Int(point.y), 583)
        let phase = Double(key % 1024) / 1024
        let frame: Int
        var bend: CGFloat = 0
        switch wind {
        case .still:
            frame = 0
        case .light:
            // A short rustle followed by a long rest. Neighbours seldom
            // advance on the same tick, even on a perfectly aligned grid.
            let tick = Int(seconds * 1.8 + phase * 16) % 16
            frame = tick < 3 ? tick + 1 : 0
        case .breeze, .strong:
            let speed = wind == .strong ? 1.0 : 0.68
            frame = Int(seconds * asset.fps * speed + phase * 4)
            if plant && asset.height > 30 {
                let t = seconds * speed * 2.1 - point.x * 0.012 + point.y * 0.004
                let gust = sin(t) * 0.74 + sin(1.7 * t + phase * 4) * 0.26
                bend = (gust * CGFloat(asset.height) * (wind == .strong ? 0.026 : 0.010)).rounded()
            }
        }
        return image(asset.id, frame: frame).map { ($0, bend) }
    }
}
