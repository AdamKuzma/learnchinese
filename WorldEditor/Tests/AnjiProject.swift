import AppKit

/// Compile with the editor sources instead of StudioApp.swift. Never write
/// over an open document: an older editor may still have a pending autosave.
@main @MainActor
struct AnjiProject {
    static func main() throws {
        let args = CommandLine.arguments
        let bundle = Bundle(url: URL(fileURLWithPath: args[1]))!
        let art = try JadeArt(bundle: bundle)
        if args[2] == "--pronunciation" {
            // Compare syllables, not tones. Inspect differences manually:
            // ICU does not always know names, polyphones or erhua.
            func plain(_ text: String) -> String {
                text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US"))
                    .filter(\.isLetter)
            }
            for role in Anji.allCases {
                let npc = try role.character(bundle: bundle)
                for line in npc.greetings + npc.dialogue.flatMap({ [$0.question, $0.answer] }) {
                    guard let latin = line.text.applyingTransform(.mandarinToLatin, reverse: false) else { continue }
                    if plain(latin).replacingOccurrences(of: "er", with: "r") != plain(line.pinyin).replacingOccurrences(of: "er", with: "r") {
                        print(role.rawValue, line.text, line.pinyin)
                    }
                }
            }
            return
        }
        let source = URL(fileURLWithPath: args[2])
        let world = try JadeWorld.read(source, art: art)
        print(world.name, world.characters.map(\.name))
        for m in world.maps {
            print(m.id == world.start ? "*" : "-", m.name, m.columns, m.rows, "ready:", m.published,
                  "interior:", m.interior != nil, "spawn:", m.spawn, "gates:", m.gates.compactMap { world.map($0.destination)?.name })
        }
        guard args.count >= 4 else { return }
        let output = URL(fileURLWithPath: args[3])
        guard !FileManager.default.fileExists(atPath: output.path) else { throw JadeIssue("Choose a new output path.") }
        var editable = world
        editable.isPublication = nil
        if args.contains("--lane") { try AnjiLane.install(in: &editable, art: art) }
        let studio = Studio(art: art, world: editable)
        try studio.addAnji(bundle: bundle)
        let result = studio.world
        precondition(result.maps == editable.maps && result.characters.starts(with: world.characters))
        try result.checkStructure(art: art)
        try result.checkCharacters(placements: true)
        for character in result.characters.dropFirst(world.characters.count) {
            print(character.name, character.schedule.map { shift in
                "\(shift.time.rawValue): \(result.map(shift.mapID)!.name) (\(shift.cell.x),\(shift.cell.y))"
            })
        }
        try result.write(output)
        let restored = try JadeWorld.read(output, art: art)
        precondition(restored == result)
        print("Verified editable copy:", output.path)
        if args.contains("--publish-bundled") {
            guard source.lastPathComponent == "JadeWorld.json", world.characters.isEmpty,
                  world.maps.count == 2, world.name == "Willow Creek", result.characters.count == 5 else {
                throw JadeIssue("Expected the original empty Willow Creek publication.")
            }
            let release = try result.publication(art: art)
            let backup = output.deletingLastPathComponent().appendingPathComponent("BeforeAnji.json")
            try FileManager.default.copyItem(at: source, to: backup)
            guard try JadeWorld.read(backup, art: art) == world else { throw JadeIssue("Source changed.") }
            try release.write(source)
            let saved = try JadeWorld.read(source, art: art).publication(art: art)
            precondition(saved == release)
            print("Verified game publication:", saved.maps.map(\.name), saved.characters.map(\.name))
        }
        art.install(result.imports)
        for (index, map) in result.maps.enumerated() where map.interior != nil || map.published {
            let w = Int(map.bounds.width), h = Int(map.bounds.height)
            guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { continue }
            ctx.translateBy(x: 0, y: CGFloat(h))
            ctx.scaleBy(x: 1, y: -1)
            JadeRenderer.draw(map, in: ctx, art: art, seconds: 0, time: .midday, residents: result.residents(in: map, time: .midday))
            let image = NSBitmapImageRep(cgImage: ctx.makeImage()!)
            let dest = output.deletingPathExtension().appendingPathExtension("map\(index).png")
            try image.representation(using: .png, properties: [:])?.write(to: dest, options: .withoutOverwriting)
        }
    }
}
