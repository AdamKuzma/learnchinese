// From the repo root: swiftc -parse-as-library -D WALL_CHECKS LearnChinese/Game/WorldKit/*.swift WorldEditor/Tests/JadeWallChecks.swift -o /tmp/JadeWallChecks
// Run /tmp/JadeWallChecks [optional-preview.png] against the source atlas.
#if WALL_CHECKS
import CoreGraphics
import Foundation
import ImageIO

@main struct JadeWallChecks {
    static func main() throws {
        let path = FileManager.default.currentDirectoryPath + "/LearnChinese/Game/WorldKit/Art"
        let art = try JadeArt(bundle: Bundle(path: path)!)
        for timber in JadeInterior.Timber.allCases {
            let asset = art.entries["room_end_\(timber.rawValue)"]!
            precondition(asset.frames.count == 1 && asset.width == 8 && asset.height == 38)
        }
        var map = JadeMap("Corners", columns: 20, rows: 15, base: "wood")
        map.interior = JadeInterior()
        func paint(_ x: Int, _ y: Int) {
            let c = JadeCell(x,y)
            map[c].partition = true
            map[c].wallFinish = "a_inside_tea"
        }
        for y in 2...14 where y != 9 { paint(8,y) }
        for x in 0...15 { paint(x,6) }
        for y in 7...10 { paint(15,y) }
        for x in 15...19 { paint(x,10) }
        for x in 2...5 { paint(x,9) }
        for y in 10...12 { paint(2,y) }
        let width = Int(map.bounds.width), height = Int(map.bounds.height)
        let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                            bytesPerRow: width*4, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.scaleBy(x: 1, y: -1)
        ctx.interpolationQuality = .none
        func checkCoverage(_ rects: [CGRect], openings: [CGRect] = []) {
            ctx.clear(map.bounds)
            let room = JadeRoomDrawing(map, style: map.interior!, art: art)
            for foreground in [false, true] {
                room.draw(in: ctx, visible: map.bounds, foreground: foreground)
            }
            let bytes = ctx.data!.assumingMemoryBound(to: UInt8.self)
            for rect in rects + openings {
                let alpha: UInt8 = openings.contains(rect) ? 0 : 255
                for y in Int(rect.minY)..<Int(rect.maxY) {
                    for x in Int(rect.minX)..<Int(rect.maxX) {
                        precondition(bytes[4*(y*width+x)+3] == alpha, "Unexpected wall coverage at \(x),\(y)")
                    }
                }
            }
        }
        checkCoverage([
            CGRect(x: 200, y: 0, width: 8, height: 216),
            CGRect(x: 200, y: 240, width: 8, height: 120),
            CGRect(x: 368, y: 120, width: 8, height: 144),
            CGRect(x: 368, y: 216, width: 112, height: 48),
            CGRect(x: 56, y: 192, width: 8, height: 120)
        ], openings: [JadeCell(8,9).rect])
        if let file = CommandLine.arguments.dropFirst().first {
            JadeRenderer.draw(map, in: ctx, art: art, seconds: 0, time: .midday)
            let out = CGImageDestinationCreateWithURL(URL(fileURLWithPath: file) as CFURL, "public.png" as CFString, 1, nil)!
            CGImageDestinationAddImage(out, ctx.makeImage()!, nil)
            precondition(CGImageDestinationFinalize(out))
        }
        // Single-tile ends and longer dividers must leave exactly as many
        // visible rows as the player can walk through.
        for gap in 1...2 {
            map = JadeMap("Door", columns: 20, rows: 15, base: "wood")
            map.interior = JadeInterior(wall: "a_inside_ivory", timber: .walnut)
            for x in [3,7,11] {
                for y in 4...6 { paint(x,y) }
                for y in (7+gap)...(7+gap+(x-3)/2) { paint(x,y) }
            }
            let xs = [3,7,11]
            checkCoverage(xs.map { CGRect(x: $0*24+8, y: (7+gap)*24, width: 8, height: 24) },
                          openings: xs.map { CGRect(x: $0*24, y: 168, width: 24, height: gap*24) })
        }
        map = JadeMap("Empty", columns: 20, rows: 15, base: JadeInterior.outside)
        map.interior = JadeInterior()
        for y in 2...8 { paint(6,y) }
        for x in 6...10 { paint(x,8) }
        precondition(map.partitionProfile(JadeCell(6,8)) == .face)
        checkCoverage([CGRect(x: 152, y: 168, width: 112, height: 48)])
        // The same post shifts eight pixels west when the left side fills.
        for y in 5...7 { map[JadeCell(5,y)].surface = "wood" }
        checkCoverage([
            CGRect(x: 144, y: 96, width: 16, height: 10),
            CGRect(x: 144, y: 96, width: 8, height: 120)
        ])
    }
}
#endif
