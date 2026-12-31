import Foundation
import CoreGraphics

/// A recipe, not a bitmap. All the layers use the traveler's 26 × 40 grid.
nonisolated struct JadeAppearance: Codable, Hashable {
    enum Face: String, Codable, CaseIterable {
        case female = "Female", male = "Male"
    }

    enum Hair: String, Codable, CaseIterable {
        case bun = "Cloud bun", doubleBuns = "Twin buns", topknot = "Topknot", pony = "Ponytail"
        case long = "Silk", waves = "Waves", braids = "Braids", bob = "Bob"
        case part = "Parted", sweep = "Sweep", crop = "Crop", curls = "Curls"
        case spikes = "Tufts", knot = "Low knot", braid = "Side braid", bald = "Bald"
    }

    enum Outfit: String, Codable, CaseIterable {
        case ruqun = "Ruqun", tang = "Tang jacket", changshan = "Changshan"
        case apron = "Tea apron", robe = "Scholar", qipao = "Qipao"
        case vest = "Fisher", banbi = "Banbi", guardCoat = "Guard", farm = "Farmer"
    }

    enum Accessory: String, Codable, CaseIterable {
        case none = "None", blossom = "Peony", pin = "Hairpin", earrings = "Drops"
        case glasses = "Specs", headband = "Band", moustache = "Whiskers", beard = "Beard"
    }

    enum Skin: String, Codable, CaseIterable {
        case porcelain, almond, honey, wheat, bronze, umber, cocoa

        // Jaw shadow, half-tone, cheeks in light, sun rim, blush.
        var ramp: [UInt32] {
            switch self {
            case .porcelain: [0xc37966, 0xf4ae90, 0xffd8b0, 0xffefd3, 0xfa9385]
            case .almond:    [0xba6951, 0xeb966e, 0xffc899, 0xffe4b7, 0xf98571]
            case .honey:     [0xc06946, 0xef985c, 0xffc47f, 0xffe2a0, 0xfa8e64]
            case .wheat:     [0xa6563c, 0xd57b4c, 0xf1a669, 0xffcc86, 0xe37858]
            case .bronze:    [0x853e36, 0xba613f, 0xdf8953, 0xffb677, 0xd4604a]
            case .umber:     [0x633132, 0x934537, 0xb96745, 0xe99760, 0xb94b42]
            case .cocoa:     [0x4a252f, 0x703532, 0x99513d, 0xc77953, 0x983739]
            }
        }
    }

    enum HairColor: String, Codable, CaseIterable {
        case ink, raven, walnut, chestnut, copper, plum, flax, smoke, silver, snow

        var ramp: [UInt32] {
            switch self {
            case .ink:      [0x211b2c, 0x352638, 0x553849, 0x896055]
            case .raven:    [0x1b1a2a, 0x272638, 0x424360, 0x77769a]
            case .walnut:   [0x301e29, 0x472932, 0x683c37, 0xa06647]
            case .chestnut: [0x3d232c, 0x613231, 0x964b33, 0xda8847]
            case .copper:   [0x522733, 0x8c392c, 0xc96336, 0xf8a456]
            case .plum:     [0x321c33, 0x4c2645, 0x7a4460, 0xba687a]
            case .flax:     [0x754037, 0xb0663d, 0xe49d58, 0xffdc88]
            case .smoke:    [0x322c3e, 0x504758, 0x766976, 0xb49e91]
            case .silver:   [0x53445c, 0x847c8c, 0xb0adb5, 0xeee0c9]
            case .snow:     [0x795d62, 0xb89b91, 0xe6d0bb, 0xfff6d6]
            }
        }
    }

    enum Eyes: String, Codable, CaseIterable {
        case onyx, brown, amber, hazel, jade, ocean, violet, slate

        var color: UInt32 {
            switch self {
            case .onyx: 0x403544
            case .brown: 0x884633
            case .amber: 0xd58330
            case .hazel: 0x86803d
            case .jade: 0x379579
            case .ocean: 0x4383ac
            case .violet: 0x9462ac
            case .slate: 0x758197
            }
        }
    }

    enum Silk: String, Codable, CaseIterable {
        case jade, pine, lake, indigo, iris, mulberry, rose, cinnabar, persimmon, gold, pearl, charcoal

        var ramp: [UInt32] {
            switch self {
            case .jade:      [0x183a43, 0x206260, 0x299888, 0x74d7aa]
            case .pine:      [0x223937, 0x395b38, 0x729342, 0xb7ce65]
            case .lake:      [0x27375d, 0x34587e, 0x418fc1, 0x7bd5e4]
            case .indigo:    [0x27213e, 0x3a3766, 0x54589a, 0x989ade]
            case .iris:      [0x3a2444, 0x62417c, 0x946cb9, 0xd2a4e3]
            case .mulberry:  [0x481f39, 0x77264a, 0xa93f65, 0xe97683]
            case .rose:      [0x753348, 0xb35262, 0xe7858e, 0xffbeb0]
            case .cinnabar:  [0x531f30, 0x982934, 0xd7422c, 0xff8350]
            case .persimmon: [0x682933, 0xa0492b, 0xe27732, 0xffb851]
            case .gold:      [0x763c2f, 0xb5682f, 0xf0ac3b, 0xffdf76]
            case .pearl:     [0x785859, 0xb4917e, 0xf1d6aa, 0xfff1d0]
            case .charcoal:  [0x211f31, 0x343145, 0x4d4d60, 0x86818a]
            }
        }
    }

    var face: Face = .female
    var skin: Skin = .almond
    var eyes: Eyes = .brown
    var hair: Hair = .bun
    var hairColor: HairColor = .ink
    var outfit: Outfit = .ruqun
    var fabric: Silk = .jade
    var trim: Silk = .pearl
    var accessory: Accessory = .pin

    static var teaMerchant: Self { Self() }

    // Immutable images, bounded even while the editor cycles through combinations.
    private final class Cache: @unchecked Sendable {
        let images = NSCache<NSString, CGImage>()
        init() { images.countLimit = 256 }
    }
    private static let cache = Cache()

    func sprite() -> CGImage {
        sprite(facing: "down", frame: -1)
    }

    /// Down, up, left or right. Negative frames rest; 0...3 loop through a step on each foot.
    func sprite(facing: String, frame: Int) -> CGImage {
        let pose = Pose(facing: Facing(rawValue: facing) ?? .down, frame: frame < 0 ? -1 : frame % 4)
        let key = [face.rawValue, skin.rawValue, eyes.rawValue, hair.rawValue, hairColor.rawValue,
                   outfit.rawValue, fabric.rawValue, trim.rawValue, accessory.rawValue,
                   pose.facing.rawValue, String(pose.frame)]
            .joined(separator: "/") as NSString
        if let image = Self.cache.images.object(forKey: key) { return image }
        var art = Portrait(self, pose: pose)
        let image = art.render()
        Self.cache.images.setObject(image, forKey: key)
        return image
    }
}

private extension JadeAppearance {
    enum Facing: String { case down, up, left, right }

    nonisolated struct Pose {
        let facing: Facing
        let frame: Int

        // Right leg leads on the first contact. Between contacts the trailing foot lifts.
        var stride: Int { frame == 0 ? 1 : frame == 2 ? -1 : 0 }
        var lift: Int { frame == 1 ? -1 : frame == 3 ? 1 : 0 }
        var profile: Bool { facing == .right || facing == .left }
        var ponyRoot: Int { profile ? 8 : facing == .up ? 7 : 17 }
    }

    nonisolated struct Portrait {
        let look: JadeAppearance
        let pose: Pose
        var drop = 0
        var palette = [UInt32](repeating: 0, count: 128)
        var pixels = [UInt32](repeating: 0, count: 26 * 40)

        init(_ look: JadeAppearance, pose: Pose) {
            self.look = look
            self.pose = pose
            // x outline; e/W/G/i eye; r mouth; n/v/V trousers; g/y/Y gold;
            // P/Q linen; R/F blossoms. Other inks come from the chosen dyes.
            func inks(_ keys: String, _ rgb: [UInt32]) {
                for (key, color) in zip(keys.utf8, rgb) {
                    palette[Int(key)] = ((color << 8) | 255).bigEndian
                }
            }
            inks("xeWGir", [0x2b2130, 0x211829, 0xfff3d7, 0xcab2af, look.eyes.color, 0x793637])
            inks("nvVgyYPQRF", [0x30304a, 0x445274, 0x7188a0, 0x954c33, 0xe09a36,
                                 0xffdc76, 0xffedc9, 0xc4a08a, 0xc93649, 0xff8690])
            inks("spfwc", look.skin.ramp)
            inks("dhbl", look.hairColor.ramp)
            inks("omaA", look.fabric.ramp)
            inks("tuTU", look.trim.ramp)
        }

        // Patterns are top-down. Mirroring keeps the anchor at the outside edge.
        mutating func stamp(_ x: Int, _ y: Int, _ rows: String, flip: Bool = false, swing: Int = 0) {
            for (j, row) in rows.split(whereSeparator: \.isWhitespace).enumerated() {
                let line = y + j + drop
                let origin = x + swing * ((3 * j + 2) / 4)
                for (i, key) in row.utf8.enumerated() where key != 46 {
                    let local = flip ? origin - i : origin + i
                    let column = pose.facing == .left ? 25 - local : local
                    let ink = palette[Int(key)]
                    precondition(ink != 0 && (0..<26).contains(column) && (0..<40).contains(line))
                    pixels[line * 26 + column] = ink
                }
            }
        }

        mutating func pair(_ x: Int, _ y: Int, _ rows: String) {
            stamp(x, y, rows)
            stamp(25 - x, y, rows, flip: true)
        }

        mutating func render() -> CGImage {
            // Anchor the soles first. Lower the rest on contact, keeping even the tallest knots in frame.
            if pose.profile { profileLegs() } else { legs() }
            drop = abs(pose.stride)
            switch pose.facing {
            case .down:
                backHair()
                clothes()
                face()
                frontHair()
                accessory()
            case .up:
                clothes()
                rearHead()
            case .left, .right:
                profileClothes()
                profileHead()
            }
            let data = pixels.withUnsafeBytes { Data($0) }
            return CGImage(width: 26, height: 40, bitsPerComponent: 8, bitsPerPixel: 32,
                           bytesPerRow: 104, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                           bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                           provider: CGDataProvider(data: data as CFData)!, decode: nil,
                           shouldInterpolate: false, intent: .defaultIntent)!
        }
    }
}

nonisolated private extension JadeAppearance.Portrait {
    mutating func legs() {
        let rear = pose.facing == .up
        for flip in [false, true] {
            let leg = flip == rear ? 1 : -1
            let foot = leg * pose.stride
            let x = flip ? 19 : 6
            stamp(x, 28, "..xvvvn ..xvnnn ..xVvvn ..xvvnx", flip: flip)
            if pose.lift == leg {
                stamp(x, 32, "..xvvnx ..xvnnx ..xQvnx ..xTvnx .xvvvnx .xxxxxx", flip: flip)
            } else if foot != 0 {
                let near = rear ? foot < 0 : foot > 0
                if near {
                    stamp(x, 32, ".xvVvnx .xvvnnx .xvvnx. xQPvnx. xTvvnx.", flip: flip)
                    stamp(flip ? 20 : 5, 37, rear ? ".xvvvnx .xnnnnx .xxxxxx" : ".xVVvnx xQvvvnx xxxxxxx", flip: flip)
                } else {
                    stamp(x, 32, "..xvvnx ..xvnnx ..xQvnx ..xTvnx ..xvvnx ..xnnnx ..xxxxx", flip: flip)
                }
            } else {
                stamp(x, 32, ".xvVvnx .xvvnnx .xvvnx. .xQPnx. .xTvnx.", flip: flip)
                stamp(x, 37, rear ? ".xvvnx. .xnnnx. .xxxxx." : ".xVVnx. xQvvnx. xxxxxx.", flip: flip)
            }
        }
    }

    mutating func clothes() {
        stamp(6, 18, """
            ..xxxxxxxxxx..
            .xmmaassmmomx.
            xmaAaaaaaammox
            xmaAaaaaaaamox
            .xaaaaaaaamox.
            .xmaAaaaammox.
            .xmaaaamaamox.
            .xmmmmmmmmmmx.
            .xmaAaaaammox.
            .xmaaaaaammox.
            .xmaamaammomx.
            .xoooooooooox.
            """)
        if pose.facing == .up { rearOutfit() } else { frontOutfit() }
        sleeves()
    }

    mutating func frontOutfit() {
        switch look.outfit {
        case .ruqun, .banbi:
            stamp(7, 19, """
                .mPTmppmTPm.
                .aAPTmuTPam.
                .aaaPTTPaam.
                .maaUTPaamm.
                .mauTPaaamm.
                """)
            stamp(5, 24, """
                ...tttttttttt...
                ..xUTTTYYTTTux..
                ..xuuuygYuuuux..
                ..xmaATmaTTmmx..
                ..xmaaTmaTTmmx..
                .xmaaATmaTuammx.
                .xmAaATmmuuaamx.
                .xmaaaTmmTmamox.
                xmAmaaTmauamaomx
                xmaamATmauaaammx
                xUTTTTUTTTTTTuux
                .xxxxxxxxxxxxxx.
                """)
            if look.outfit == .banbi {
                stamp(7, 19, ".tUTmssmTut. .uUTTmmTTut. .UTTTTTTTut. .uTTTTTTTut. .tuyTTTTyut. .tttttttttt.")
                stamp(8, 26, "ouYYyaayYo oyaayyyamo ommaaaaaao")
            }
        case .tang:
            stamp(8, 18, """
                .tut..tut.
                .uUTTTTut.
                .aatTTtam.
                .aaayoaam.
                .aAmoamaa.
                .aaYgyamm.
                .aaaoaaam.
                .aaYgyamm.
                .maaoaaam.
                .aaYgyamm.
                uTTTutTTTu
                """)
        case .changshan, .robe:
            stamp(6, 25, """
                .xmaaaaamaamx.
                .xmAaaamammox.
                .xmaaaamammox.
                .xmaAamamaamx.
                xmaaaamamaamox
                xmAaammamaamox
                xmaamammammmox
                xmaamamammamox
                xmaamamaamamox
                xUTTTTTTTTTuux
                .xxxxxxxxxxxx.
                """)
            if look.outfit == .robe {
                stamp(8, 18, """
                    .uUPssPUu.
                    .aTPQQPTm.
                    .aaTPPTmm.
                    .aauPUTam.
                    .aaPUTaam.
                    .aPUTaaam.
                    .PUTaaaam.
                    tttttttttt
                    UTTTYYTTTu
                    uuuugyuuut
                    ...TuTu...
                    ...TuTu...
                    ..TuuTu...
                    ..Yg.yy...
                    """)
            } else {
                stamp(9, 18, ".ttuutt. .uTTTtu. ..uTyy.. ....aTy. ......Ty .......T ......Yy .......T .......T ......Yy .......u .......u")
            }
        case .apron:
            stamp(7, 19, """
                .UamspssmaT.
                .UaaomomaaT.
                .UTTTTTTTuu.
                .uTTTYyTTTu.
                .uTTTTTTTuu.
                gyYYYYyyyyyg
                xUUTTTTTTuux
                xUTTTTTTTuux
                xUTuuuuuTuux
                xUTUTTTuTuux
                xUTuTTuuTuux
                xUTTTTTTTuux
                xuuuuuuuuuux
                .xxxxxxxxxx.
                """)
        case .qipao:
            stamp(7, 18, """
                ...tUTTTt...
                ...aUTTua...
                .aaAayYTaam.
                .aaaaaamYym.
                .aaamaaaaTu.
                .maaaaaaaTy.
                .maaAaaaaTu.
                .maaaaaaaTy.
                .maAaaaaaTu.
                .maaamamaTu.
                .maamaamaTu.
                xmAaamaamTux
                xmaaamayyTux
                xmaaaayYYyux
                xmaaaamyymox
                xUTTTTTTuuox
                .xxxxxxxxxx.
                """)
        case .vest:
            stamp(7, 19, """
                .aamtssumaa.
                .aamuTTtmaa.
                .AayUTTtyam.
                .aamUTTtmaa.
                .aamuTTtmaa.
                .AayuTTtyam.
                .aamuTTtmaa.
                .aamUTTtmaa.
                .mamuttumaa.
                .mmogyygomm.
                """)
        case .guardCoat:
            stamp(6, 19, """
                .tUTTTTTTTuut.
                xTuuvvvvvnuutx
                xyyVvvVvvVvyyx
                .xnvVvvVvvvnx.
                .xvVvvVvvVvnx.
                .xnvvvvvvvvnx.
                .xgyyyYYyyygx.
                .xooooygoooox.
                .xAaamnnmaamx.
                xmaamonnomaamx
                xmaamonnoaammx
                xTTutx..xtuTTx
                .xxxx....xxxx.
                """)
        case .farm:
            stamp(8, 18, """
                ..UTssTu..
                ..mTuuTm..
                ..aUTTua..
                ...uTua...
                ...Tuaa...
                ..Tuamaa..
                .Tuaamaa..
                ggyyyyyygg
                yyYggggyyy
                .ygaaamaa.
                .yy.Aaaam.
                .gg.......
                """)
        }
    }

    mutating func rearOutfit() {
        // Continue the same seams around the shoulders. No lapels or fasteners on this side.
        stamp(8, 19, "maUTTTTuao aaammmmaam")
        switch look.outfit {
        case .ruqun, .banbi:
            if look.outfit == .banbi {
                stamp(8, 19, "uUTTTTTTtu UTTTTTTTuu uTTTTTTTuu tuuTTTTuut .tuuuuuut.")
            }
            stamp(5, 24, """
                ...tttttttttt...
                ..xUTTTTTTTTux..
                ..xuuuuttuuuux..
                ..xmAamaamaamx..
                ..xmaamAamaamx..
                .xmAamaaaamaamx.
                .xmaammAaaamaox.
                .xAamamaaaamaox.
                xmaamAmaaaammaox
                xAaamamAaaammamx
                xUTTTTUTTTTTTuux
                .xxxxxxxxxxxxxx.
                """)
            stamp(9, 24, "tt....tt tUTttTTt .uTYYTu. ..uttT.. .uT..Tt. .Tt..uT. uT....Tt yy....yy")
        case .robe, .changshan:
            stamp(6, 25, """
                .xmaaaamaamox.
                .xmAaaamaamox.
                .xmaaaamaamox.
                .xmaAaaaammox.
                xmaamaaaammamx
                xmAamaaaammamx
                xmaamAaaammamx
                xAamamaamaamox
                xmaamaAamaamox
                xUTTTTTTTTTuux
                .xxxxxxxxxxxx.
                """)
            if look.outfit == .robe { stamp(8, 25, "tttttttttt UTTTTTTTTu uuuuuuuuut") }
        case .guardCoat:
            stamp(6, 19, """
                .tUTTTTTTTuut.
                xTuvVVvvvvvutx
                xyyVvvvvvvnyyx
                .xnvVvnnvVvnx.
                .xvvvnyynvvnx.
                .xnvVvnnvvvnx.
                .xgyyyyyyyygx.
                .xoooooooooox.
                .xmAaammaamox.
                xmaaaammammamx
                xmaamammamamox
                xUTTTTTTTTTuux
                .xxxxxxxxxxxx.
                """)
        case .qipao:
            stamp(7, 26, """
                .mAaaamaam.
                .maaAamaam.
                .maaaamaam.
                xmAaaamaamox
                xmaaaamaamox
                xmaaaammaaox
                xmaAammmaamx
                xUTTTTTTTuux
                .xxxxxxxxxx.
                """)
        case .apron:
            stamp(8, 19, "UT......Tu .UT....Tu. ..UT..Tu.. ...UTTu... ....uu.... gyyyyyyyyg UTTuYYuTTu ..uTuuTu.. .uT.uu.Tu. ....uT.... ...uT.T...")
        case .tang: stamp(8, 28, "uTTTTTTTTu")
        case .vest:
            stamp(8, 20, "TuaaaaaauT TuaAaaamuT ua......au")
            stamp(8, 28, "mmogyygomm")
        case .farm: stamp(8, 25, "ggyyyyyygg yyYggggyyy")
        }
    }

    mutating func sleeves() {
        let rows: String
        switch look.outfit {
        case .ruqun, .robe:
            rows = """
                ...xmax
                ..xAamx
                ..xaamx
                .xAaamx
                .xamaax
                xmaAamx
                xaaammx
                xUTTTux
                .xuuux.
                ..xwp..
                ...xx..
                """
        case .vest, .banbi:
            rows = ".xAax xAamx xamam xUUux xUTux xTTux .xutx .xwpx .xfsx ..xx."
        case .farm, .qipao:
            rows = ".xAax xAamx xaaax xUTux xuux. .xpsx .xfpx .xwpx .xfsx ..xx."
        default:
            rows = ".xamx .xAax xAamx xaaax xammx xUTux .xutx .xwpx .xfsx ..xx."
        }
        let wide = look.outfit == .ruqun || look.outfit == .robe
        let edge = wide ? 2 : 4
        if pose.stride == 0 {
            pair(edge, 20, rows)
        } else {
            let flip = pose.stride > 0
            stamp(flip ? edge + 1 : 24 - edge, 19, rows, flip: !flip)
            // The nearer hand swings out, turning the cuff towards us.
            let hand = pose.facing == .up ? "xppx xssx .xx." : "xwfx xfpx .xx."
            stamp(flip ? 26 - edge : edge - 1, 20, rows, flip: flip)
            stamp(flip ? 24 - edge : edge + 1, wide ? 29 : 27, hand, flip: flip)
        }
    }

    // MARK: - Profile, drawn facing right

    mutating func profileLegs() {
        for leg in [-1, 1] { // far, then near
            switch leg * pose.stride {
            case 1:
                stamp(11, 28, """
                    xvvnnx
                    .xvvvnx
                    .xvVvvnx
                    ..xvvvnx
                    ..xvVvnx
                    ...xvvvnx
                    ...xvvvnx
                    ....xQPPx
                    ....xvTTx
                    ....xvvVvx
                    ....xnvvvQx
                    ....xxxxxxx
                    """)
                if leg == -1 { stamp(16, 37, "nnvv nnnvv") }
            case -1:
                stamp(4, 28, """
                    ......xnvvvx
                    .....xnvVvvx
                    .....xnvvvx
                    ....xnvVvx
                    ...xnvvvx
                    ...xnvvx
                    ..xnvvvx
                    .xQQPPx
                    .xvTTx
                    xnvvvx
                    .xnvvVx
                    ..xxxxx
                    """)
                if leg == -1 { stamp(5, 37, "nnvv .nnnv") }
            default:
                if pose.lift == leg {
                    stamp(5, 28, """
                        .....xvvvnx
                        .....xvVvvnx
                        ......xvVvvx
                        .....xvvvnx
                        ....xvvvnx
                        ...xQvvnnx
                        .xvTTnnxx
                        xnvvvx
                        .xvvVvx
                        ..xxxxx
                        """)
                } else {
                    let x = leg == -1 ? 11 : 9
                    stamp(x, 28, "xvvvnx xvvvnx xvVvnx xvvvnx xvVvnx xvvvnx xvvvnx xQPPnx xvTTnx xvvVVvx xnvvvVQx xxxxxxxx")
                }
            }
        }
    }

    mutating func profileClothes() {
        if pose.stride != 0 {
            stamp(10, 20, ".xmmx xmmmx xmmmx xommx xommx xommx xtuux xpppx xpssx .xxx.", swing: pose.stride)
        }
        stamp(7, 18, """
            ...xxxxxx...
            ..xmssppTx..
            .xmaaaaamTx.
            .xmaAaaaamTx
            .xmaaaaamamx
            .xmaaaaamamx
            .xmaaaaammox
            .xmmmmmmmmox
            .xmAaaaaammx
            .xmaaaaammox
            .xmaaaammmox
            .xooooooooox
            """)
        switch look.outfit {
        case .ruqun, .robe, .banbi, .changshan:
            stamp(6, 25, """
                ..xmAaaaammox.
                ..xmaaaaammox.
                ..xmaaaamammx.
                ..xmAaamammox.
                .xmaaaamammomx
                .xmAaaamamaomx
                .xmaaaamaamomx
                xmAaaamamammox
                xmaaaamamaamox
                xUTTTTTTTTTuux
                .xxxxxxxxxxxx.
                """)
            if look.outfit == .ruqun || look.outfit == .banbi {
                stamp(7, 24, ".xtttttttttx xUTTTTTTTTYx .xuuuuuuuygx")
                stamp(14, 27, "Tma Tma Tma Tma uam uam uam")
                if look.outfit == .banbi { stamp(9, 20, "uUTTTTTTu uTTTTTTTu uTTTTTTut tttttttyt") }
            } else if look.outfit == .robe {
                stamp(9, 25, "ttttttttt UTTTTTTTY uuuuuuugy")
            } else {
                stamp(16, 20, "Ty .T .T .Y .T .T .T .y")
            }
        case .tang: stamp(15, 20, "uT ..Y ..o ..Y ..o ..Y ..o ..Y TTu")
        case .vest: stamp(15, 20, ".T .Ty .Tu .Tu .Ty .Tu .Tu .Tu ogg")
        case .farm: stamp(9, 25, "ggyyyyyyg yyYggggyy")
        case .apron:
            stamp(8, 20, """
                .T......U
                ...T....U
                .....T..U
                .......TU
                gyyyyyyyyy
                xUTTTTTTTux
                xmaaaauTTux
                xmaaaauTTux
                xmaaaauTTux
                xooooouTTux
                ......uTTux
                ......uuux.
                ......xxx..
                """)
        case .guardCoat:
            stamp(7, 19, """
                .tUTTTTTTt.
                .xuvVvvvntx
                .xyVvvvvnyx
                .xvVvvvvvnx
                .xvvVvvvvnx
                .xnvvvvvnnx
                .xgyyyyYYgx
                .xoooooooox
                xmaaaammaamx
                xmaaaommaamx
                xmaaoxxmaamx
                xTTux..xTTux
                .xxx....xxx.
                """)
        case .qipao:
            stamp(8, 26, "xmaaaammox xmaaaammox xmaaaammox xmaaammmox xmaaaaaymx xmaamaYyyx xmaammaymx xUTTuxtuux .xxxx.xxx.")
        }

        // Swing opposite the planted leg. The sleeve and hand share one stepped diagonal.
        let arm: String
        switch look.outfit {
        case .ruqun, .robe:
            arm = "..xamx. .xAamox .xaammx .xAaamx xmaaaamx xmaaAamx xmaaammx xUTTTTux .xuuuux. ..xwpx.. ...xx..."
        case .vest, .banbi:
            arm = ".xAax xAaamx xaaamx xUUTux xUTTux xTTTux .xutx .xfpx .xfsx ..xx."
        case .farm, .qipao:
            arm = ".xAax xAaamx xaaamx xUTTux .xuux .xpsx .xfpx .xwpx .xfsx ..xx."
        default:
            arm = ".xamx xAAamx xAaamx xaaamx xammmx xUTTux .xutx .xwpx .xfsx ..xx."
        }
        stamp(look.outfit == .ruqun || look.outfit == .robe ? 8 : 9, 20, arm, swing: -pose.stride)
    }

    // MARK: - Heads

    mutating func headShape() {
        stamp(4, 2, """
            ......xxxxxx......
            ....xxwwffffxx....
            ..xxwwwwwffffpxx..
            .xwwwwffffffffppx.
            .xwwffffffffffppx.
            xpwfffffffffffpppx
            xpfwwffffffffffppx
            xpffwwfffffffffppx
            xsfffffffffffffpsx
            xspffffffffffpppsx
            xsppffffffffffppsx
            xpfpffffffffffpfpx
            xspfwffffffffwfpsx
            .xspfccffffccfpsx.
            ..xspffffffffpsx..
            ...xdppffffppdx...
            .....xdsppsdx.....
            """)
    }

    mutating func face() {
        headShape()
        if look.face == .female {
            stamp(7, 11, """
                .pp......pp.
                eeee....eeee
                .Wie....Wie.
                .diiffffiid.
                .ccffppffcc.
                """)
            stamp(10, 16, "fcrrcf")
        } else {
            stamp(7, 10, """
                .ddd....ddd.
                ...p....p...
                .dee....eed.
                .WGe....GeW.
                .diiffffiid.
                .cfffppfffc.
                """)
            stamp(6, 16, "xspfffrrfffpsx xsppffffffppsx .xxssppppssxx.")
        }
    }

    mutating func backHair() {
        switch look.hair {
        case .long, .braids, .waves:
            pair(2, 7, """
                ...xxxxxxx
                ..xbhhhhdd
                ..xhhhhddd
                ..xhhddhdd
                .xbhhddddd
                .xhhhdhddd
                .xhhddhddd
                .xhhdhhddd
                .xhhddhddd
                .xhhddhddd
                .xhhdhhddd
                xbhhdhhddd
                xhhdhhdddx
                xhhdhdddx.
                xhhdhdddx.
                xhddhddx..
                xhdhdddx..
                xddhddx...
                xdhddx....
                .xddx.....
                ..xx......
                """)
            if look.hair == .waves { waves() }
        case .pony:
            stamp(pose.ponyRoot, 3, """
                .xxxxx...
                xbhhhdx..
                xhlbhhdx.
                xdhblhhdx
                xddhbhhdx
                .xddhhhdx
                ..xdhhdx.
                ..xdhhdx.
                ..xhhddx.
                ..xhhddx.
                .xbhhddx.
                .xhhhdhdx
                .xhhddhdx
                xhhddhhdx
                xhhddhdx.
                xdhddhdx.
                .xdhhddx.
                .xdhbhhdx
                ..xdhbbhx
                ...xhhhdx
                ...xhhddx
                ...xhddx.
                ...xddx..
                ...xx....
                """, flip: pose.profile)
        case .bob:
            pair(2, 9, """
                ..xhhddd
                .xbhhddd
                .xhhbhdd
                .xhhbhdd
                .xhhhddd
                .xhhdddd
                .xhhdddd
                .xhdhddd
                xhhddhdd
                xdddhdxx
                .xxxxx..
                """)
        case .knot:
            stamp(1, 12, ".xxxxx. xbhbhdx xlhhhdx xbhdddx xhdhddx .xdddxx ..xxx..")
        default: break
        }
    }

    mutating func waves() {
        let locks = """
            ..xbhh
            .xbhhb
            .xhhbh
            ..xhhh
            ...xhh
            ..xbhh
            .xbhhd
            .xhhdd
            xhhddh
            xhdhhh
            .xdhhd
            ..xhdh
            ..xhdh
            .xhddx
            .xddx.
            ..xx..
            """
        if pose.profile { stamp(0, 14, locks) } else { pair(0, 14, locks) }
    }

    mutating func crown() {
        guard look.hair != .bald else { return }
        // Reuse the crown silhouettes in every view, changing the locks below.
        switch look.hair {
        case .crop, .knot:
            stamp(4, 2, """
                .....xxxxxxxx.....
                ...xxbbhhbhhhxx...
                ..xlbbhhbhbhhhdx..
                .xlbhbhhhhdhhhdhx.
                .xbhhbhhhdhhdhhdx.
                xbhhhhhdhddhhhdddx
                xhhdhhddhddhddhddx
                """)
        case .bun, .topknot, .doubleBuns, .pony:
            stamp(3, 3, """
                ......xxxxxxxx......
                ....xxbbbhhhhhxx....
                ...xblbhbhhhbhhdx...
                ..xlbbhhbhhhhbhhdx..
                .xbhhhhhhdhhhhhhdhx.
                .xhhhdhhdhhhhhdhddx.
                """)
        default:
            stamp(3, 1, """
                ........xxxxxx......
                .....xxxbbbhhhxx....
                ...xxbhhhbhhbhhdx...
                ..xblbhbbhhhhbhhdx..
                .xlbhhbhhhhdhhhhdhx.
                .xbhhbhhhdhhhdhhhdx.
                xbhhhbhhdhhhdhhdhhdx
                xhhhhdhhhdhhdhhddhdx
                """)
        }
    }

    mutating func frontHair() {
        crown()
        switch look.hair {
        case .long, .doubleBuns, .bob:
            stamp(3, 7, """
                xbhblbhhbhhhbhhhhhdx
                xhhbhhbhhhdhhhdhdddx
                xhhhdhhdhhddhhdhdddx
                xhdhdddpddddpddpdddx
                xhddpppfppppfppfpddx
                xhdd............dddx
                .xhd............ddx.
                .xhd............ddx.
                .xd..............dx.
                """)
            if look.hair == .long {
                pair(4, 14, "xhd. xhd. .xhd .xhd .xhd .xhd .xhd .xdd ..xd ..x.")
            }
        case .bun, .part, .waves, .braid:
            stamp(3, 7, """
                .xbhhlbhhhdhhbhhhdx.
                xbhhbhhhhdpdhhbhhhdx
                xhhhhdhhdpfpdhhhdddx
                xhhdhddppfffppdhdddx
                xhdddppfffffffpddhdx
                .xdd............ddx.
                .xd..............dx.
                """)
            if look.hair == .waves || look.hair == .braid {
                pair(4, 11, "xhd xhd xhd .hd .hd .xd .xd xhdd xhd .xd ..x")
            }
        case .crop, .knot, .topknot:
            stamp(4, 8, """
                xhhdhddhhdddhdhddx
                xhddppddddppppdddx
                xddpffppppffffpddx
                .dd............dd.
                .d..............d.
                """)
        case .braids, .sweep, .pony:
            stamp(3, 7, """
                .xbhhbhhlbhhhhdhhdx.
                xbhhhbbbhhhhdhdhhhdx
                xhhhbhhhhhdhdpdhhddx
                xhhhhhdddhddpfpdhddx
                xhhdhdppddppfffpdddx
                .xdddp..p.......ddx.
                .xd..............dx.
                """)
        case .curls:
            pair(2, 3, """
                ....xxxx...
                ..xxlbhhx..
                .xbhhddhh..
                .xhhdbhhd..
                xbhhlhhddbh
                xhhdhhddbhh
                .xhdhddhhdh
                xbhdddhhddd
                xhhdppddppp
                .xdd.......
                ..x........
                """)
        case .spikes:
            stamp(3, 7, """
                xbhhbhhhbbhhhhhhhdhx
                xhhhhdhhhdhhhdhdhhdx
                .xhdhhdhdpdhddphdddx
                xhdhddpdpfpddpfpdhhx
                .xddpfpffffpfffpddxx
                .xd..............dx.
                """)
        case .bald: break
        }
        hairDetails()
    }

    mutating func hairDetails() {
        switch look.hair {
        case .bun, .topknot:
            let x = look.hair == .bun ? 7 : 9
            stamp(pose.profile ? x - 3 : pose.facing == .up ? 17 - x : x, 0, """
                ..xxxxx..
                .xlbbhhx.
                xbbhhbhdx
                xhhdhhdhx
                .xdddddx.
                .tUTTTut.
                """)
        case .doubleBuns:
            let bun = ".xxxx.. xblbhx. xbhhhdx xhhdddx .xdddtU ..xtUTu ...ut.."
            if pose.profile { stamp(5, 1, bun) } else { pair(1, 1, bun) }
        case .pony:
            stamp(pose.ponyRoot, 2, "xtUUt. .tUTx. ..tYTx ...tut ....t.", flip: pose.profile)
        case .braids:
            let plait = ".xdhx .xbhd .xhbd .xdhx xbhx. xhbdx .xdhx xbhx. xhbdx .xdhx xUTux .xhdx .xddx ..xx."
            if pose.profile {
                stamp(4, 15, plait)
                stamp(10, 15, plait)
            } else {
                pair(3, 15, plait)
            }
        case .braid:
            let plait = "..xhdx .xbhdx .xhhdd xbhddx xhhdx. .xbhdx .xhhdx xbhddx xhhdx. .xbhdx .xhddx xUTTux .xhhx. .xddx. .xdx.."
            stamp(pose.facing == .down ? 17 : 8, 15, plait, flip: pose.facing != .down)
        case .spikes:
            stamp(3, 0, "....xx......x...xx.. .....xbx..xxhxxxhx.. .xxxxxhbxxbhhhbhx... ..xlbbhhbhhhhhhbhx..")
        default: break
        }
    }

    mutating func rearHead() {
        headShape()
        if look.hair != .bald {
            if look.hair == .long || look.hair == .waves || look.hair == .bob { backHair() }
            crown()
            stamp(3, 8, """
                xhhbhhbhhhbhhbhhhdhx
                xbhhhbhhdhhhhhdhhhdx
                xhhbhhhdhhdhhhhhdhdx
                xhhhhdhhhdhhhhdhdddx
                .xhdhhhdhhhhdhhdhdx.
                .xhhdhhdhhdhhdhdddx.
                ..xhdhhdhddhdhhddx..
                ..xdhhdhddhhddhddx..
                ...xddhhdhdhddhdx...
                ....xdddddhddddx....
                ......xxddddxx......
                """)
            switch look.hair {
            case .long, .waves, .bob:
                stamp(4, 12, """
                    bhhhdhhhhdhhhdhd
                    hhbhdhbhhdhbhhdh
                    hhhdhhhhhhdhhhdh
                    hhdhhdhhdhhhdhdd
                    hhdhhdhhdhhhdhdd
                    hhdhddhhdhhdhhdd
                    dhdhddhddhddhddd
                    xddhdddddhdddxdx
                    """)
                if look.hair != .bob {
                    stamp(6, 18, """
                        hhhdhhdhhhdh
                        hhdhhdhhdhdd
                        dhhhhdhhdhdd
                        dhhhdhhdhhdd
                        hhhdhhddhhdh
                        dhhdhdddhhdd
                        hdhdhdddhddh
                        xdhddhdddddx
                        .xdddhddxdx.
                        ..xdxddx.x..
                        ...x.xx.....
                        """)
                }
            case .pony: backHair()
            case .knot: stamp(8, 12, "..xxxxx.. .xbhlbhx. xbhbhhhdx xhhdhdbdx .xhhdddx. ..xxxxx..")
            case .sweep: stamp(6, 7, "....bbhhlbbh ..bbhhbhhhhd bhhhbhhhhddd hhhhhhdddd.. hhdddd......")
            case .curls:
                pair(2, 4, "...xxbhhx .xblhhdhh .xhhdhhdd xbhhhdhdh xhddhhhdh .xhhdbhdh xbhddhhdd xhhdhhddh .xhdhhddd ..xhdhhdd ...xdhhdd ....xdddd .....xxx.")
            case .spikes:
                pair(3, 12, "xhhddhhd .xdhddhh .xddhhdd ..xhdhhh ..xxddhd ....xddh .....xxd")
            default: break
            }
            hairDetails()
        }
        switch look.accessory {
        case .glasses: pair(4, 12, "gY x.")
        case .headband:
            stamp(3, 7, "xtuuuuutttttuuuuuutx xUTTTTTTTTTTTTTTTuux xttttttttttttttttttx")
            stamp(9, 7, "xtu..utx xtUTTUtx .xuTTux. ..uTtu.. .uT.tTu. uTt..ut. tt...tt.")
        case .beard: pair(5, 15, "dh .dh ..dd")
        case .earrings, .pin, .blossom: accessory()
        case .none, .moustache: break
        }
    }

    mutating func profileHead() {
        if look.hair == .pony || look.hair == .knot { backHair() }
        stamp(4, 2, """
            ......xxxxxx......
            ....xxwwwfffxx....
            ..xxwwwfffffffxx..
            .xwwwfffffffffffx.
            .xwwffffffffffffx.
            xpwffffffffffffffx
            xpfffffffffffffffx
            xpfffffffffffffffx
            xsppfffffffffffffx
            xsppfffffffffffffx
            xspppffffffffffffx
            xspppppffffffffffx
            .xspppspfffpfffffwx
            ..xssspppfffccffpx
            ....xsspppfffffrrx
            .....xsspppffffpx
            ......xxssppppxx
            """)
        if look.face == .female {
            stamp(16, 11, ".pp. eeee .Wie .dii ccff ...c")
        } else {
            stamp(17, 10, "ddd. ..p. dee. WGe. dii. cff.")
            stamp(14, 17, "pffffpx sppppxx")
        }
        if look.hair != .bald {
            crown()
            stamp(3, 8, """
                xbhhbhhhbhhhhdhdhdx
                xhhbhhhdhhhhdhddpp
                xhhhdhhhhdhddpp...
                xhhdhhdhhdhdp.....
                .xhhhdhhddhd......
                .xdhhdhhddhd......
                .xhhddhhdxd.......
                ..xddhdddx........
                ...xddddx.........
                ....xxxx..........
                """)
            switch look.hair {
            case .bob, .long, .doubleBuns:
                stamp(13, 7, "hhbhhhbhdx hhhhhdhddx hhdhddhddx hddpddpddx ddppppppp. hd. hd. xd.")
            case .pony, .sweep, .braids:
                stamp(12, 7, "bbbhhhhdhdx hhhbhhhdhdx hhhhhhdpddx hdhhddpp.p. dhddpp..... ddp........")
            case .crop, .knot, .topknot:
                stamp(12, 8, "hdhddhhdhx dhddppdddx dpppffpppx pfff.....")
            case .spikes: stamp(11, 8, "hdhhdhhhdhdx hhdddhddpddx dddpddppfpd. ddp.p......")
            case .curls:
                stamp(2, 4, "...xxbhhx .xblhhdhh .xhhdhhdd xbhhhdhdh xhddhhhdh .xhhdbhdh xbhddhhdd xhhdhhddh .xhdhhddd")
                stamp(13, 6, "hhbdhhhdx hdhlhhddhx hhdhhddhdx dhhddhhdx. ddhddpddx. .pppp.pp..")
            default: break
            }
            if look.hair == .long || look.hair == .waves || look.hair == .bob {
                stamp(2, 12, ".xbhhhdhdx .xhhbhhddx .xhhhhdhdx .xhhhdhhdx .xhhdhhddx xbhhdhhddx xhhddhhdx. .xddddddx.")
                if look.hair != .bob {
                    stamp(2, 19, "xhhdhhddx xhhdhhddx xhddhddx. xhdhhddx. xhdhddx.. xddhdx... xdhddx... .xddx.... ..xx.....")
                }
                if look.hair == .waves { waves() }
            }
            hairDetails()
        }
        stamp(9, 12, ".ss. swfp spfp .ss.")
        switch look.accessory {
        case .earrings: stamp(9, 15, ".Y .g PY Ty .x")
        case .glasses: stamp(11, 11, ".....xxxxx xggggx...gx .....x...x. .....g...g. ......xxx..")
        case .headband: stamp(3, 6, ".xtttuuuuuuuTTTTTtux xuuTTTTTTTTTTTTTYYTx xtttttttttttttttyytx")
        case .moustache: stamp(17, 15, "...dhx .dhrrx dhdd..")
        case .beard:
            stamp(12, 14, "d......... hd.....dhx dhhbhdhrrx .dhbhhhhdx ..xdhbhhdx ...xdhhdx. ....xhdx.. .....xdx.. ......x...")
        case .blossom, .pin: accessory()
        case .none: break
        }
    }

    mutating func accessory() {
        let rear = pose.facing == .up
        switch look.accessory {
        case .none: break
        case .blossom:
            let x = pose.profile ? 8 : rear ? 23 : 2
            stamp(x, 5, "..xx.. .xFPxx xFFFRx xFYyFF .RFFRx .xRRx. ..yx.. ..Y...", flip: rear)
        case .pin:
            let x = pose.profile ? 12 : rear ? 9 : 16
            stamp(x, 3, ".....xyx ...xgYYx ..gYyx.. gyYx.y.. ....xUx. ....xTx. .....y..", flip: rear || pose.profile)
        case .earrings:
            pair(4, 14, ".Y .g PY Ty .x")
        case .glasses:
            stamp(5, 11, "..xxxx....xxxx.. xg....gggg....gx .x....x..x....x. .g....g..g....g. ..xxxx....xxxx..")
        case .headband:
            stamp(3, 6, ".xtuuuuTTTTuuuuttux. xTUUTTTTTYYTTTTTuutx xtttuuuuuyyuuuuttttx")
        case .moustache:
            stamp(8, 15, "..dh..hd.. .dhhrrhhd. dhd....dhd")
        case .beard:
            stamp(6, 14, """
                .d..........d.
                .hd..bhhb..hd.
                .bhhhdrrdhhhd.
                .dhhbhhhhbhhd.
                ..dhhbhhhhdx..
                ...xhhbhhdx...
                ....xhhdhx....
                ....xdhdx.....
                .....xdx......
                """)
        }
    }
}
