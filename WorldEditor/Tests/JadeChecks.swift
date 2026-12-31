import AppKit
import SwiftUI

private final class SpeechFixture: URLProtocol {
    static var requests = 0
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.requests += 1
        precondition(request.httpMethod == "POST" && request.url!.path.hasPrefix("/v1/text-to-speech/"))
        precondition(request.value(forHTTPHeaderField: "xi-api-key") == "fixture")
        if request.url!.lastPathComponent == "restricted" {
            let response = HTTPURLResponse(url: request.url!, statusCode: 402, httpVersion: nil, headerFields: nil)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(#"{"detail":{"status":"paid_plan_required","message":"Voice Library not included"}}"#.utf8))
            client?.urlProtocolDidFinishLoading(self)
            return
        }
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        // Ten silent MPEG-1 Layer III frames, 128 kbps, 44.1 kHz.
        let frame = Data([0xff, 0xfb, 0x90, 0x64]) + Data(count: 413)
        client?.urlProtocol(self, didLoad: Data(Array(repeating: frame, count: 10).joined()))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

/// Runs with the standalone Command Line Tools too (no XCTest SDK required).
@main @MainActor
struct JadeChecks {
    static func main() throws {
        let app = URL(fileURLWithPath: CommandLine.arguments[1])
        let output = app.deletingLastPathComponent()
        guard let bundle = Bundle(url: app) else { throw JadeIssue("App bundle missing") }
        let art = try JadeArt(bundle: bundle)
        let project = StarterWorld.make(art)
        let villageMap = project.maps[0]
        let board = villageMap.objects.first { $0.asset == "s_notice_board" }!
        let rect = board.bounds(art.entries[board.asset]!)
        let hit = JadeRenderer.object(at: CGPoint(x: rect.midX, y: rect.midY), in: villageMap, art: art, seconds: 0)
        precondition(hit?.id == board.id)
        let word = JadeWord(board, art: art)!
        precondition(word == JadeWord("公告栏", "Notice board"))
        let parts = JadeLexicon.segments("为什么喜欢？")
        precondition(parts.map(\.text) == ["为什么", "喜欢", "？"] && parts.last?.english == nil)
        for sentence in ["找李明了解房子的情况。", "我想了解你。"] {
            let entry = JadeLexicon.segments(sentence).first { $0.text == "了解" }
            precondition(entry?.english == "to understand; to learn about")
        }
        for (text, expected) in [
            ("听说您手艺好。", ["听说","您","手艺","好","。"]),
            ("二十分钟", ["二十","分钟"]), ("三十六枚金币", ["三十六","枚","金币"]),
            ("一下午", ["一","下午"]), ("一下锅", ["一","下锅"]),
            ("看水吧", ["看","水","吧"]),
            ("手艺也没丢。", ["手艺","也","没","丢","。"]),
            ("搬家具", ["搬","家具"]), ("搬家", ["搬家"]),
            ("做把手", ["做","把手"]), ("搭把手", ["搭把手"]),
            ("租房子", ["租","房子"]), ("两个人", ["两","个","人"]),
            ("要不要长住", ["要不要","长住"]), ("三根木棍", ["三","根","木棍"])
        ] {
            precondition(JadeLexicon.segments(text).map(\.text) == expected, "Word boundaries: \(text)")
        }
        for item in JadeItem.allCases {
            precondition(JadeLexicon.segments(item.chinese).count == 1, "Split item: \(item.chinese)")
        }
        let legacy = try JSONDecoder().decode(JadeWord.self, from: Data(#"{"chinese":"了解","english":"find out about"}"#.utf8))
        precondition(legacy.english == "to understand; to learn about" && legacy.pinyin == "liǎojiě")
        let suite = "jade.test.\(UUID())"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let book = JadeJournal(defaults: defaults)
        book.toggle(word)
        precondition(JadeJournal(defaults: defaults).words == [word])
        book.toggle(word)
        precondition(JadeJournal(defaults: defaults).words.isEmpty)
        try project.checkStructure(art: art)
        try checkQuest(art)
        try checkEditableCottage(art, bundle)
        for entry in art.catalog {
            precondition(!entry.join || entry.frames.count == 4)
            if entry.layer == .terrain { precondition(entry.width == 24 && entry.height == 24) }
            precondition(art.image(entry.id, frame: entry.frames.count - 1) != nil)
        }
        let exported = try project.publication(art: art)
        precondition(exported.maps.count == 2 && project.maps.count == 3 && exported.prefabs.isEmpty)
        let json = output.appending(path: "JadeWorld.json")
        try exported.write(json)
        let loaded = try JadeWorld.read(json, art: art)
        precondition(loaded == exported)
        try checkMapImport(project, art, bundle, output)
        try checkCharacters(project, art, output)
        try checkRoutines(art)
        try checkAnji(project, art, bundle)
        try checkFarming(project, art, output)
        let voice = ElevenVoiceAPI.Voice(id: "hidden_test_id", name: "Lan", labels: ["accent": "Mandarin", "gender": "female"])
        precondition(voice.mandarin && voice.title == "Lan · Mandarin · female")
        let other = ElevenVoiceAPI.Voice(id: "hidden_test_id", name: "Lee", labels: ["accent": "British"])
        precondition(!other.mandarin && other.title == "Lee · British")
        var requests = 0
        let account = VoiceAccount(configured: "fixture") { _ in
            requests += 1
            return [voice, other]
        }
        account.load()
        account.load()
        let deadline = Date(timeIntervalSinceNow: 2)
        while account.loading && Date() < deadline { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01)) }
        account.load()
        precondition(requests == 1 && !account.loading && account.voices?.count == 2)
        print("Voice list reuse, Chinese and non-Chinese labels without IDs OK (offline fixture).")
        try checkSpeech()
        if CommandLine.arguments.contains("--install-example") {
            let example = output.deletingLastPathComponent().appending(path: "LearnChinese/Game/Maps/JadeWorld.json")
            guard !FileManager.default.fileExists(atPath: example.path) else {
                throw JadeIssue("Not overwriting a published world.")
            }
            try exported.write(example)
        }
        print("Atlas: \(art.catalog.filter { $0.category != "_internal" && $0.id == $0.libraryID }.count) assets. Publication excludes draft and prefabs. Round trip OK.")
        var invalid = project
        invalid.maps[1].published = false
        precondition((try? invalid.publication(art: art)) == nil)
        invalid = project
        invalid.maps[2].published = true
        precondition((try? invalid.publication(art: art)) == nil)
        invalid = project
        invalid.maps[1][invalid.maps[1].spawn].blocked = true
        precondition((try? invalid.publication(art: art)) == nil)
        invalid = project
        invalid.maps[0].tiles.removeLast()
        precondition((try? invalid.checkStructure(art: art)) == nil)
        invalid = project
        invalid.maps[0].gates[0].destination = UUID()
        precondition((try? invalid.checkStructure(art: art)) == nil)
        try checkEditing(art, output)
        try checkLegacyTeaHouse(project, art, output)
        try checkInteriors(art, output)
        try checkFurniture(art, output)
        try checkMargins(art)
        checkTravel(loaded)
        try checkRoads(art)
        checkCache(loaded.maps[0], art)
        checkContours(art)
        checkSprites(art)
        try checkPlot(loaded.maps[0], art, output)
        try checkLandscape(art, output)
        try checkRelief(art, output)
        try checkWind(art, output)
        let saves = FileManager.default.temporaryDirectory.appending(path: "JadeTests-\(UUID())")
        defer { try? FileManager.default.removeItem(at: saves) }
        let snapshot = Studio(art: art, world: project, defaults: defaults, progressDirectory: saves)
        snapshot.url = saves.appending(path: "Example.jade.json")
        let zoom = snapshot.zoom, pan = snapshot.pan
        snapshot.togglePlay()
        precondition(snapshot.playing)
        checkClock(snapshot)
        let run = snapshot.playSession!
        let mei = project.characters.first!
        let offer = mei.offers.first { $0.sells }!
        try run.bag.trade(offer, at: mei, buying: true)
        let li = JadeCharacter.questGuest("李明")
        precondition(run.bag.questReply("liAsk", npc: li, after: nil) == "li")
        _ = run.bag.inspect("椅子")
        precondition(run.project.maps[0].gates.contains { $0.destination == run.home?.yard.id })
        run.player = JadeWalker(in: run.home!.yard)
        run.bag.select(.leek)
        let plot = JadeCell(9,6)
        try run.bag.tend(plot, in: run.home!.yard, player: run.player, art: art,
                         now: Date.timeIntervalSinceReferenceDate - 10)
        run.bag.select(.carrot)
        _ = run.encounters.meet(mei, at: .morning)
        snapshot.togglePlay()
        precondition(snapshot.previewClock == nil && snapshot.world == project && snapshot.zoom == zoom && snapshot.pan == pan)
        let reopen = Studio(art: art, world: project, defaults: defaults, progressDirectory: saves)
        reopen.url = snapshot.url
        reopen.togglePlay()
        let restored = reopen.playSession!
        precondition(restored.clock.minutes == run.clock.minutes && restored.player.mapID == run.player.mapID)
        precondition(restored.bag.quest.inspected == ["椅子"] && restored.bag.coins == 100 - offer.price)
        precondition(restored.bag.remaining(offer, at: mei) == run.bag.remaining(offer, at: mei))
        precondition(restored.bag.selectedSeed == .carrot && restored.bag.count(offer.item) == run.bag.count(offer.item))
        precondition(restored.encounters.meet(mei, at: .morning).0 == mei.greetings[1])
        let checkpoint = restored.checkpoint(now: Date.timeIntervalSinceReferenceDate)
        let later = JadePlaySession(world: project, start: villageMap, save: checkpoint, now: checkpoint.savedAt + 3600)
        let crop = later.bag.plant(in: later.home!.yard, at: plot)!
        precondition(abs(checkpoint.savedAt + 3600 - crop.planted - 10) < 2)
        restored.player = JadeWalker(in: villageMap)
        precondition(reopen.flush())
        var edited = project
        edited.maps[0][villageMap.spawn].blocked = true
        edited.characters[0].name = "新名字"
        let changed = Studio(art: art, world: edited, defaults: defaults, progressDirectory: saves)
        changed.url = reopen.url
        changed.togglePlay()
        let resumed = changed.playSession!
        precondition(resumed.project.characters[0].name == "新名字")
        precondition(resumed.player.point != villageMap.spawn.centre && edited.maps[0].standable(resumed.player.point))
        precondition(resumed.bag.coins == restored.bag.coins)
        changed.togglePlay()
        changed.switchMap(edited.maps[1].id)
        changed.togglePlay(fromSelectedMap: true)
        precondition(changed.playSession?.player.mapID == edited.maps[1].id && changed.playSession?.bag.coins == restored.bag.coins)
        changed.togglePlay()
        changed.url = saves.appending(path: "Other.jade.json")
        changed.togglePlay()
        precondition(changed.playSession?.bag.coins == 100)
        var farm = JadeMap("Farm", columns: 8, rows: 8)
        farm.spawn = JadeCell(3,3)
        let soil = JadeCell(3,4)
        farm[soil].surface = "soil"
        let fresh = JadePlaySession(world: JadeWorld(name: "Farm", map: farm), start: farm)
        fresh.bag.select(.leek)
        try fresh.bag.tend(soil, in: farm, player: fresh.player, art: art, now: 1)
        let planted = fresh.checkpoint(now: 2)
        farm[soil].surface = "water"
        let flooded = JadePlaySession(world: JadeWorld(name: "Farm", map: farm), start: farm, save: planted)
        precondition(flooded.bag.plant(in: farm, at: soil) == nil)
        let removed = JadePlaySession(world: project, start: villageMap, save: planted)
        precondition(removed.player.mapID == villageMap.id && removed.bag.fields[farm.id] == nil)
        print("Project-specific Stop, quit and resume, quest house, clock, stock, crops, NPC edits and safe relocation OK.")
        for (i, map) in project.maps.enumerated() {
            try render(map, art: art, time: map.time, at: output.appending(path: "JadeMap-\(i).png"),
                       residents: project.residents(in: map, time: map.time))
        }
        try render(project.maps[0], art: art, time: .night, at: output.appending(path: "JadeNight.png"))
        try render(project.maps[0], art: art, time: .morning, at: output.appending(path: "JadeMorning.png"))
        try render(project.maps[0], art: art, time: .golden, at: output.appending(path: "JadeAfternoon.png"))
        print("Playtest state isolation and native rendering OK.")
        if CommandLine.arguments.contains("--window") {
            try renderWindow(snapshot, at: output.appending(path: "JadeStudio.png"))
        }
    }

    static func checkMapImport(_ project: JadeWorld, _ art: JadeArt, _ bundle: Bundle, _ output: URL) throws {
        let suite = "JadeChecks.\(UUID())"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let file = output.appending(path: "ImportCheck.jade.json")
        var source = project
        source.maps.append(JadeMap("Home", columns: 12, rows: 8, base: "wood"))
        try source.write(file)
        let editor = Studio(art: art, world: project, defaults: defaults)
        editor.load(file)
        editor.resume(bundle: bundle)
        let pending = editor.pendingMaps
        precondition(pending.count == 5 && pending.allSatisfy {
            $0.group == "Cottages" && !$0.published && $0.gates.isEmpty && $0.standable($0.spawn.centre)
        })
        editor.add(pending[0])
        precondition(editor.pendingMaps.count == 4)
        editor.undo()
        editor.edit { $0.properties["live"] = "not yet autosaved" }
        let live = editor.world
        editor.url = output.appending(path: "JadeWorld.json")
        editor.importPendingMaps()
        precondition(editor.error != nil && editor.world == live && editor.pendingMaps == pending && editor.dirty)
        editor.error = nil
        editor.url = file
        editor.libraryTab = 1
        var panel: NSHostingView<AnyView>?
        if CommandLine.arguments.contains("--window") {
            _ = NSApplication.shared
            panel = NSHostingView(rootView: AnyView(LibraryPanel(studio: editor).background(Color.panel)
                .preferredColorScheme(.dark).tint(.jade)))
            panel?.frame = CGRect(x: 0, y: 0, width: 282, height: 690)
        }
        func snapshot(_ name: String) throws {
            guard let panel else { return }
            panel.layoutSubtreeIfNeeded()
            let rep = panel.bitmapImageRepForCachingDisplay(in: panel.bounds)!
            panel.cacheDisplay(in: panel.bounds, to: rep)
            try rep.representation(using: .png, properties: [:])!.write(to: output.appending(path: name))
        }
        try snapshot("JadeMapsPending.png")
        editor.importPendingMaps()
        try snapshot("JadeMapsImported.png")
        var expected = live
        expected.maps += pending
        precondition(editor.world == expected && editor.active == pending[0].id && editor.pendingMaps.isEmpty && !editor.dirty)
        editor.importPendingMaps()
        precondition(editor.world == expected)
        editor.undo()
        precondition(editor.world == live)
        editor.undo(redo: true)
        precondition(editor.world == expected)
        let reopened = Studio(art: art, world: project, defaults: defaults)
        reopened.resume(bundle: bundle)
        precondition(reopened.world == expected && reopened.pendingMaps.isEmpty)
        reopened.removeMap(pending[0].id)
        precondition(reopened.pendingMaps.isEmpty)
        print("One-click map import: 4 → 9, live edits, failed save retry, undo/redo, relaunch and one-time consumption OK.")
    }

    static func checkClock(_ studio: Studio) {
        let clock = studio.previewClock!
        precondition(clock.date == "星期一 第1天" && clock.time == "12:00")
        clock.tick(at: 1)
        clock.tick(at: 6)
        precondition(clock.minutes == 722 && clock.time == "12:00")
        clock.tick(at: 10.9)
        precondition(clock.time == "12:00")
        clock.tick(at: 11)
        precondition(clock.time == "12:05")
        clock.tick(at: 1440)
        precondition(clock.date == "星期一 第1天" && clock.time == "23:55")
        clock.tick(at: 1441)
        precondition(clock.date == "星期二 第2天" && clock.time == "00:00" && studio.drawingTime == .night)
        clock.pause()
        clock.tick(at: 10_000)
        precondition(clock.time == "00:00")
        for (index, label) in [(3, "星期三 第3天"), (7, "星期日 第7天"), (8, "星期一 第8天"),
                               (12, "星期五 第12天"), (13, "星期六 第13天"), (21, "星期日 第21天")] {
            clock.tick(at: 10_000 + Double((index-2) * 2880))
            precondition(clock.date == label && JadeClock(minutes: clock.minutes).date == label)
        }
        for preset in JadeTime.allCases {
            clock.jump(to: preset)
            precondition(clock.day == 21 && studio.drawingTime == preset && clock.sky.blend == 0)
        }
        for (hour, period) in [(6, JadeTime.morning), (10, .midday), (16, .golden), (19, .night)] {
            let sky = JadeDaylight(minute: hour*60)
            precondition(sky.period == period && sky.blend == 0.5)
            precondition(JadeDaylight(minute: hour*60-1).period == sky.from)
        }
        // Test the actual shade pass, not just the interpolation curve.
        let map = JadeMap("Dusk", columns: 2, rows: 2)
        func brightness(_ minute: Int) -> Int {
            let sky = JadeDaylight(minute: minute)
            let cg = CGContext(data: nil, width: 48, height: 48, bitsPerComponent: 8, bytesPerRow: 192,
                               space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: JadeGround.bitmapInfo)!
            cg.translateBy(x: 0, y: 48)
            cg.scaleBy(x: 1, y: -1)
            JadeRenderer.draw(map, in: cg, art: studio.art, seconds: 0, time: sky.period, daylight: sky)
            let pixels = cg.data!.assumingMemoryBound(to: UInt8.self)
            return (0..<(48*192)).reduce(0) { $0 + Int(pixels[$1]) }
        }
        let sunset = [1110, 1125, 1140, 1155, 1170].map(brightness)
        precondition(zip(sunset, sunset.dropFirst()).allSatisfy { $0 > $1 })
        print("Ten-second dial, midnight, calendar, preview jumps, shift boundaries and dusk shader OK.")
    }

    static func renderWindow(_ studio: Studio, at url: URL) throws {
        _ = NSApplication.shared
        let rect = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let window = NSWindow(contentRect: rect, styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .darkAqua)
        let host = NSHostingView(rootView: StudioLayout(studio: studio).preferredColorScheme(.dark).tint(.jade))
        window.contentView = host
        window.setContentSize(rect.size)
        host.layoutSubtreeIfNeeded()
        studio.surface?.fit()
        host.layoutSubtreeIfNeeded()
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { throw JadeIssue("No window buffer") }
        host.cacheDisplay(in: host.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])!.write(to: url)
        print("Native layout \(host.bounds.size) · canvas \(studio.surface?.bounds.size ?? .zero)")
        guard let canvas = studio.surface else { throw JadeIssue("No editor viewport") }
        let frame = canvas.convert(canvas.bounds, to: host)
        func panelImages(_ bitmap: NSBitmapImageRep) -> [Data] {
            let scale = CGFloat(bitmap.pixelsWide) / host.bounds.width
            let w = CGFloat(bitmap.pixelsWide), h = CGFloat(bitmap.pixelsHigh)
            let bars = [CGRect(x: 0, y: 0, width: (frame.minX - 8) * scale, height: h),
                        CGRect(x: (frame.maxX + 8) * scale, y: 0, width: w - (frame.maxX + 8) * scale, height: h)]
            return bars.map { r in
                let image = bitmap.cgImage!.cropping(to: r.integral)!
                return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
            }
        }
        let panels = panelImages(rep)
        canvas.zoom(2.7)
        studio.pan = CGPoint(x: -120, y: 80)
        host.layoutSubtreeIfNeeded()
        canvas.needsDisplay = true
        host.cacheDisplay(in: host.bounds, to: rep)
        precondition(panels == panelImages(rep), "Zoomed canvas changed sidebar pixels")
        try rep.representation(using: .png, properties: [:])!.write(to: url.deletingLastPathComponent().appending(path: "JadeZoom.png"))
        canvas.fit()
        print("Both panels unchanged after zooming and panning beyond the viewport.")
        let original = studio.world
        func event(_ type: NSEvent.EventType, _ x: Int, _ y: Int, _ flags: NSEvent.ModifierFlags = []) -> NSEvent {
            let cell = JadeCell(x, y).centre
            let point = CGPoint(x: canvas.bounds.midX + studio.pan.x + (cell.x-studio.map.bounds.midX) * studio.zoom,
                                y: canvas.bounds.midY + studio.pan.y + (cell.y-studio.map.bounds.midY) * studio.zoom)
            return NSEvent.mouseEvent(with: type, location: canvas.convert(point, to: nil), modifierFlags: flags,
                                      timestamp: 1, windowNumber: window.windowNumber, context: nil,
                                      eventNumber: 1, clickCount: 1, pressure: 1)!
        }
        studio.choose("water")
        canvas.mouseDown(with: event(.leftMouseDown, 1, 10))
        canvas.mouseDragged(with: event(.leftMouseDragged, 8, 10))
        canvas.mouseUp(with: event(.leftMouseUp, 8, 10))
        precondition((1...8).allSatisfy { studio.map[JadeCell($0, 10)].surface == "water" })
        studio.undo()
        precondition(studio.world == original)
        studio.choose("path")
        canvas.mouseDown(with: event(.leftMouseDown, 1, 1, .shift))
        canvas.mouseDragged(with: event(.leftMouseDragged, 5, 10, .shift))
        precondition(studio.world == original)
        canvas.mouseUp(with: event(.leftMouseUp, 8, 8, .shift))
        precondition((1...8).allSatisfy { studio.map[JadeCell($0, $0)].surface == "path" })
        studio.undo()
        precondition(studio.world == original)
        print("Native pointer painting, Shift-drag straight paths and undo OK.")
        var shell = JadeMap("Empty", columns: 20, rows: 14, base: "wood")
        RoomPlan.empty.apply(to: &shell)
        studio.add(shell)
        canvas.fit()
        func roomDrag(_ x: Int, _ y: Int, _ endX: Int, _ endY: Int, _ flags: NSEvent.ModifierFlags = []) {
            canvas.mouseDown(with: event(.leftMouseDown, x, y, flags))
            canvas.mouseDragged(with: event(.leftMouseDragged, endX, endY, flags))
            canvas.mouseUp(with: event(.leftMouseUp, endX, endY, flags))
        }
        studio.choose("a_inside_ivory")
        studio.use(.rectangle)
        roomDrag(2, 2, 17, 11)
        precondition(studio.map.objects.isEmpty && studio.map.tiles.filter { $0.partition == true }.count == 48)
        studio.choose("wood")
        studio.use(.fill)
        roomDrag(5, 5, 5, 5)
        precondition(studio.map.tiles.filter { $0.surface == "wood" }.count == 14 * 8)
        studio.choose("a_inside_tea")
        roomDrag(7, 3, 7, 8, .shift)
        precondition((3...8).allSatisfy { studio.map.partitionProfile(JadeCell(7,$0)) == .post })
        studio.use(.erase)
        roomDrag(7, 5, 7, 6)
        precondition(studio.map.standable(JadeCell(7,5).centre) && !studio.map.standable(JadeCell(7,4).centre))
        studio.undo()
        precondition(!studio.map.standable(JadeCell(7,5).centre))
        studio.edit { $0.interior?.ambient = 0.6; $0.time = .night }
        studio.category = "Bedroom"
        studio.choose("i_bookcase")
        roomDrag(5, 2, 5, 2)
        precondition(studio.map.objects.last?.footprint.minY == JadeCell(5,3).rect.minY)
        studio.choose("i_double_bed_lotus__right")
        roomDrag(11, 2, 11, 2)
        precondition(studio.map.objects.last?.asset == "i_double_bed_lotus__right")
        studio.choose("i_bed_cloud__left")
        canvas.mouseMoved(with: event(.mouseMoved, 14, 2))
        host.layoutSubtreeIfNeeded()
        host.cacheDisplay(in: host.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])!.write(to: url.deletingLastPathComponent().appending(path: "FurnitureStudio.png"))
        studio.choose("wood")
        studio.use(.erase)
        roomDrag(16, 9, 16, 11)
        precondition((9...11).allSatisfy { !studio.map.insideRoom(JadeCell(16,$0)) })
        while studio.active == shell.id && !studio.history.isEmpty { studio.undo() }
        precondition(studio.world == original)
        canvas.fit()
        print("Native wall outline, enclosed fill, straight timbers, doorway, cutout and undo OK.")
        studio.use(.height)
        studio.brush = 3
        func drag(_ flags: NSEvent.ModifierFlags = []) {
            canvas.mouseDown(with: event(.leftMouseDown, 5, 11, flags))
            canvas.mouseDragged(with: event(.leftMouseDragged, 9, 11, flags))
            canvas.mouseDragged(with: event(.leftMouseDragged, 5, 11, flags))
            canvas.mouseUp(with: event(.leftMouseUp, 5, 11, flags))
        }
        drag()
        precondition((4...10).allSatisfy { studio.map[JadeCell($0,11)].height == 1 })
        drag(.option)
        precondition(studio.world == original)
        studio.undo()
        studio.elevationBrush = .lower
        drag()
        precondition(studio.world == original)
        studio.elevationBrush = .set
        studio.elevation = 8
        drag()
        precondition(studio.map[JadeCell(6,11)].height == 8)
        studio.undo()
        precondition(studio.world == original)
        print("Overlapping raise/lower strokes, Option reversal, set level and undo OK.")
        studio.category = "Terrain"
        studio.showGrid = false
        studio.showTravel = false
        studio.choose("soil")
        studio.brush = 1
        studio.zoom = 2.6
        studio.pan = CGPoint(x: (studio.map.bounds.midX - 171) * studio.zoom,
                             y: (studio.map.bounds.midY - 371) * studio.zoom)
        canvas.needsDisplay = true
        host.layoutSubtreeIfNeeded()
        host.cacheDisplay(in: host.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])!.write(to: url.deletingLastPathComponent().appending(path: "JadeSwatches.png"))
        var bend = try JadeWorld.read(url.deletingLastPathComponent().appending(path: "Meadow.jade.json"), art: studio.art).maps[0]
        bend.published = true
        studio.add(bend)
        studio.switchMap(original.start)
        studio.edit { $0.spawn = JadeCell(2, 11) }
        studio.libraryTab = 1
        studio.use(.gate)
        canvas.fit()
        canvas.mouseDown(with: event(.leftMouseDown, 0, 12))
        canvas.mouseDragged(with: event(.leftMouseDragged, 0, 11))
        canvas.mouseUp(with: event(.leftMouseUp, 0, 11))
        precondition(studio.gate?.cell == JadeCell(0, 11) && studio.gate?.rows == 2)
        studio.editGate { $0.aim(from: studio.map, to: bend) }
        studio.editGate { $0.arrival = JadeCell(25, 13) }
        studio.setTwoWay(true)
        precondition(studio.gate?.returnID != nil && studio.gate?.landing(from: JadeCell(0, 12)) == JadeCell(25, 14))
        let release = try studio.world.publication(art: studio.art)
        for lane in 0...1 {
            var player = JadeWalker(in: studio.map)
            player.point = JadeCell(2,11+lane).centre
            for _ in 0..<60 where player.mapID == studio.active {
                player.step(in: release, direction: CGPoint(x: -1, y: 0), seconds: 1/60)
            }
            precondition(player.mapID == bend.id && player.point == JadeCell(25,13+lane).centre)
            for _ in 0..<30 where player.mapID == bend.id {
                player.step(in: release, direction: CGPoint(x: 1, y: 0), seconds: 1/60)
            }
            precondition(player.mapID == studio.active && player.point == JadeCell(0,11+lane).centre)
        }
        let folder = url.deletingLastPathComponent()
        let example = folder.appending(path: "Connected Roads.jade.json")
        if !FileManager.default.fileExists(atPath: example.path) { try studio.world.write(example) }
        canvas.needsDisplay = true
        host.layoutSubtreeIfNeeded()
        host.cacheDisplay(in: host.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])!.write(to: folder.appending(path: "JadeRoads.png"))
        let picker = NSHostingView(rootView: ArrivalPicker(studio: studio, gate: studio.gate!, target: bend)
            .background(Color.panel).preferredColorScheme(.dark))
        picker.frame = CGRect(origin: .zero, size: picker.fittingSize)
        picker.layoutSubtreeIfNeeded()
        let large = picker.bitmapImageRepForCachingDisplay(in: picker.bounds)!
        picker.cacheDisplay(in: picker.bounds, to: large)
        try large.representation(using: .png, properties: [:])!.write(to: folder.appending(path: "JadeArrival.png"))
        print("Walked both lanes of the Willow Creek ↔ Willow bend example.")
        studio.libraryTab = 0
        studio.use(.height)
        studio.showTravel = false
        let ridge = try JadeWorld.read(url.deletingLastPathComponent().appending(path: "Cloud Ridge.jade.json"), art: studio.art)
        studio.add(ridge.maps[0])
        studio.category = "Giant trees"
        studio.elevationBrush = .raise
        canvas.fit()
        host.layoutSubtreeIfNeeded()
        host.cacheDisplay(in: host.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])!.write(to: url.deletingLastPathComponent().appending(path: "JadeTerrainStudio.png"))

        studio.switchMap(bend.id)
        studio.zoom = 1.18
        studio.pan = CGPoint(x: 0, y: -78)
        func click(_ x: Int, _ y: Int) {
            canvas.mouseDown(with: event(.leftMouseDown, x, y))
            canvas.mouseUp(with: event(.leftMouseUp, x, y))
        }
        let initial = studio.map
        studio.choose("n_giant_bamboo_jade")
        click(19, 21)
        let planted = studio.map
        precondition(planted.objects.count == initial.objects.count + 1)
        studio.clearSelection()
        studio.use(.select)
        canvas.mouseDown(with: event(.leftMouseDown, 19, 21))
        canvas.mouseDragged(with: event(.leftMouseDragged, 19, 22))
        canvas.mouseUp(with: event(.leftMouseUp, 19, 22))
        precondition(studio.selectedObjects.first?.point == JadeCell(19,22).base)
        let moved = studio.map
        studio.deleteSelection()
        precondition(studio.map == initial)
        studio.undo()
        precondition(studio.map == moved)
        studio.use(.erase)
        click(19, 22)
        precondition(studio.map == initial)
        studio.undo()
        studio.use(.sample)
        click(19, 22)
        precondition(studio.stampingObjects && studio.stamp == "n_giant_bamboo_jade")
        studio.choose("n_giant_bamboo_gold")
        click(4, 21)
        studio.choose("n_giant_cherry")
        click(28, 9)
        studio.clearSelection()
        studio.use(.select)
        click(19, 22)
        precondition(studio.selectedObjects.first?.asset == "n_giant_bamboo_jade")
        host.layoutSubtreeIfNeeded()
        canvas.needsDisplay = true
        host.cacheDisplay(in: host.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])!.write(to: folder.appending(path: "JadeMargin.png"))
        try render(studio.map, art: studio.art, time: .midday, at: folder.appending(path: "JadeMarginPlay.png"))
        print("Off-map native placement, picking, dragging, deletion, erasing, undo and sampling OK.")

        let mei = original.characters[0]
        studio.switchMap(original.maps[1].id)
        studio.beginPlacement(mei)
        canvas.fit()
        click(8, 6)
        precondition(studio.resident?.cell == JadeCell(8, 6))
        canvas.mouseDown(with: event(.leftMouseDown, 8, 5))
        canvas.mouseDragged(with: event(.leftMouseDragged, 8, 4))
        canvas.mouseUp(with: event(.leftMouseUp, 8, 4))
        precondition(studio.resident?.cell == JadeCell(8, 5))
        studio.use(.erase)
        click(8, 5)
        precondition(studio.residents.isEmpty)
        studio.undo()
        studio.undo()
        studio.undo()
        precondition(studio.world.characters == original.characters)
        studio.use(.select)
        click(8, 5)
        precondition(studio.resident?.id == mei.id)
        host.layoutSubtreeIfNeeded()
        canvas.needsDisplay = true
        host.cacheDisplay(in: host.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])!.write(to: folder.appending(path: "JadeCast.png"))
        try characterScreens(studio, mei, folder)
        try checkPanelDismissal(studio)
        print("Character placement, drag, erase, undo and native sheet layouts OK.")
    }

    static func characterScreens(_ studio: Studio, _ npc: JadeCharacter, _ output: URL) throws {
        @discardableResult
        func snapshot<V: View>(_ view: V, _ size: CGSize, _ name: String) throws -> NSBitmapImageRep {
            let bounds = CGRect(origin: .zero, size: size)
            let window = NSWindow(contentRect: bounds, styleMask: [.titled], backing: .buffered, defer: false)
            window.appearance = NSAppearance(named: .darkAqua)
            let host = NSHostingView(rootView: view.preferredColorScheme(.dark).tint(.jade))
            window.contentView = host
            window.setContentSize(size)
            host.layoutSubtreeIfNeeded()
            let buffer = host.bitmapImageRepForCachingDisplay(in: bounds)!
            host.cacheDisplay(in: bounds, to: buffer)
            try buffer.representation(using: .png, properties: [:])!.write(to: output.appending(path: "\(name).png"))
            return buffer
        }
        for page in CharacterEditor.Page.allCases {
            try snapshot(CharacterEditor(studio: studio, character: npc, page: page),
                         CGSize(width: 839, height: 680), "JadeCharacter\(page.rawValue)")
        }
        let village = studio.world.maps[0]
        for viewport in StudioViewport.allCases {
            let touch = viewport != .desktop
            let clock = JadeClock(start: .midday)
            clock.tick(at: 0)
            clock.tick(at: 2 * (touch ? 1440*2+430 : 305))
            let view = JadePlayView(world: studio.world, art: studio.art, start: village, clock: clock,
                                    touch: touch, previewInsets: viewport.safeInsets)
            let rep = try snapshot(view, viewport.size ?? CGSize(width: 850, height: 480),
                                   viewport == .portrait ? "JadeClockPhone" : "JadeClock\(viewport.rawValue)")
            if touch {
                // Village terrain must reach the home indicator, even below the joystick.
                let row = rep.pixelsHigh - 6
                let colors = Set(stride(from: 0, to: rep.pixelsWide, by: 10).compactMap {
                    rep.colorAt(x: $0, y: row)
                })
                guard colors.count > 3 else { throw JadeIssue("Empty strip below \(viewport) controls") }
            }
        }
        var garden = village
        garden.spawn = JadeCell(3, 13)
        var gardenWorld = studio.world
        gardenWorld.maps[0] = garden
        try snapshot(JadePlayView(world: gardenWorld, art: studio.art, start: garden, touch: false),
                     CGSize(width: 800, height: 480), "JadeHarvestAction")
        try snapshot(JadePlayView(world: gardenWorld, art: studio.art, start: garden, touch: true),
                     CGSize(width: 393, height: 759), "JadeHarvestTouch")
        garden.objects.removeAll { $0.asset.hasPrefix("n_crop_") }
        gardenWorld.maps[0] = garden
        try snapshot(JadePlayView(world: gardenWorld, art: studio.art, start: garden, touch: false),
                     CGSize(width: 800, height: 480), "JadeChooseSeeds")
        let scene = bitmap(studio.map, art: studio.art, time: .midday, seconds: 0, residents: studio.residents)
        for kind in ["Talk", "TalkPhone", "Shop", "Sell", "Inventory", "InventoryDesktop", "ShopLandscape"] {
            let state = JadePlayPanel(npc: kind.hasPrefix("Inventory") ? nil : npc)
            state.shopping = kind.hasPrefix("Shop") || kind == "Sell"
            state.buying = kind != "Sell"
            let size: CGSize = switch kind {
            case "Talk", "InventoryDesktop": CGSize(width: 800, height: 580)
            case "ShopLandscape": CGSize(width: 734, height: 332)
            default: CGSize(width: 393, height: 759)
            }
            var inventory = JadeBag()
            if kind.hasPrefix("Inventory") {
                _ = inventory.collect("木棍")
                _ = inventory.collect("竹子")
            }
            try snapshot(ZStack {
                Image(decorative: scene, scale: 1).resizable().interpolation(.none).scaledToFill()
                    .frame(width: size.width, height: size.height).clipped()
                JadeConversationView(panel: state, art: studio.art, bag: .constant(inventory), back: {}, close: {})
            }, size, "Jade\(kind)")
        }
    }

    // Exercise dismissal in a live SwiftUI hierarchy. Isolated screenshots
    // of a constant panel never run the transaction that removes the view.
    static func checkPanelDismissal(_ studio: Studio) throws {
        let bounds = CGRect(x: 0, y: 0, width: 800, height: 600)
        let window = NSWindow(contentRect: bounds, styleMask: [.titled], backing: .buffered, defer: false)
        var map = studio.map
        map.spawn = JadeCell(8, 6)
        let clock = JadeClock(start: .midday)
        let suite = "jade.window.\(UUID())"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let journal = JadeJournal(defaults: defaults)
        let view = JadePlayView(world: studio.world, art: studio.art, start: map, clock: clock, touch: false, journal: journal)
        var host = NSHostingView(rootView: view)
        window.contentView = host
        window.setContentSize(bounds.size)

        window.alphaValue = 0.01
        window.orderBack(nil)
        defer { window.orderOut(nil) }
        host.layoutSubtreeIfNeeded()
        window.makeFirstResponder(host)

        func key(_ text: String, _ code: UInt16) {
            for type in [NSEvent.EventType.keyDown, .keyUp] {
                window.sendEvent(NSEvent.keyEvent(with: type, location: .zero, modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, characters: text, charactersIgnoringModifiers: text, isARepeat: false, keyCode: code)!)
            }
        }
        func click(_ x: CGFloat, _ y: CGFloat, flags: NSEvent.ModifierFlags = []) {
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                window.sendEvent(NSEvent.mouseEvent(with: type, location: CGPoint(x: x, y: y),
                    modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!)
            }
        }
        @discardableResult
        func checkPanel(_ visible: Bool, _ step: String) throws -> CGFloat {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
            host.layoutSubtreeIfNeeded()
            // Locate the parchment rim so the close click follows the
            // actual inventory height, including changes to its contents.
            let rep = host.bitmapImageRepForCachingDisplay(in: bounds)!
            host.cacheDisplay(in: bounds, to: rep)
            func parchment(_ y: Int) -> Bool {
                guard let color = rep.colorAt(x: rep.pixelsWide / 2, y: y)?.usingColorSpace(.sRGB) else { return false }
                return color.redComponent > 0.95 && color.greenComponent > 0.87 && color.blueComponent > 0.63
            }
            let scale = CGFloat(rep.pixelsHigh) / bounds.height
            guard visible == parchment(rep.pixelsHigh - Int(25 * scale)) else {
                throw JadeIssue("Unexpected playtest panel after \(step)")
            }
            guard visible, let top = (0..<rep.pixelsHigh).first(where: parchment) else { return 0 }
            return bounds.height - CGFloat(top) / scale
        }
        try checkPanel(false, "initial layout")
        click(735, 569)
        try checkPanel(false, "gold is read-only")
        click(186, 569)
        try checkPanel(true, "collectibles categories")
        click(230, 460)
        try checkPanel(true, "empty bookshelf")
        key("\u{1b}", 53)
        try checkPanel(true, "back to collectibles")
        key("c", 8)
        try checkPanel(false, "close collectibles")
        click(140, 569)
        let listTop = try checkPanel(true, "quest list")
        click(242, listTop - 111)
        let detailTop = try checkPanel(true, "quest details")
        precondition(listTop > bounds.height - 24 && abs(detailTop - listTop) < 2)
        let questRep = host.bitmapImageRepForCachingDisplay(in: bounds)!
        host.cacheDisplay(in: bounds, to: questRep)
        try questRep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]).deletingLastPathComponent().appending(path: "JadeQuest.png"))
        journal.touchLookup = true
        try checkPanel(true, "quest word targets")
        click(177, 486, flags: .command)
        try checkPanel(true, "inspect quest title")
        precondition(journal.selected?.chinese == "安顿")
        journal.toggle(journal.selected!)
        precondition(JadeJournal(defaults: defaults).words.first?.chinese == "安顿")
        journal.selected = nil
        journal.touchLookup = false
        key("q", 12)
        try checkPanel(false, "close quests")
        click(94, 569)
        let journalTop = try checkPanel(true, "journal button")
        precondition(abs(journalTop - listTop) < 2)
        key("j", 38)
        try checkPanel(false, "close journal")
        click(51, 569)
        journal.touchLookup = true
        let bagTop = try checkPanel(true, "satchel button")
        let inventoryRep = host.bitmapImageRepForCachingDisplay(in: bounds)!
        host.cacheDisplay(in: bounds, to: inventoryRep)
        try inventoryRep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]).deletingLastPathComponent().appending(path: "JadeBagLookup.png"))
        click(199, bagTop - 36, flags: .command)
        try checkPanel(true, "inventory title lookup")
        precondition(journal.selected?.chinese == "背包", "Top \(bagTop), lookup \(journal.active), selected \(String(describing: journal.selected))")
        journal.selected = nil
        try checkPanel(true, "dismiss inventory lookup")
        click(245, bagTop - 150, flags: .command)
        try checkPanel(true, "inspect seed without selecting it")
        precondition(journal.selected?.chinese == JadeCrop.leek.seed.chinese)
        journal.touchLookup = false
        key("i", 34)
        try checkPanel(false, "close satchel")
        for attempt in 0..<3 {
            key("i", 34)
            let top = try checkPanel(true, "open inventory")
            switch attempt {
            case 0: click(654, top - 34) // × in the top right of the 600pt panel
            case 1: key("\u{1b}", 53)
            default: key("i", 34)
            }
            try checkPanel(false, "close inventory")
            key("e", 14)
            try checkPanel(true, "talk")
            if attempt == 0 {
                journal.touchLookup = true
                let titleTop = try checkPanel(true, "inspect words")
                click(199, titleTop - 26, flags: .command)
                try checkPanel(true, "speaker title lookup")
                precondition(journal.selected == JadeWord("林梅", "Lin Mei"))
                journal.selected = nil
                try checkPanel(true, "dismiss speaker lookup")
                let rep = host.bitmapImageRepForCachingDisplay(in: bounds)!
                host.cacheDisplay(in: bounds, to: rep)
                let output = URL(fileURLWithPath: CommandLine.arguments[1]).deletingLastPathComponent()
                try rep.representation(using: .png, properties: [:])!.write(to: output.appending(path: "JadeLookup.png"))
                click(217, 102, flags: .command)
                try checkPanel(true, "inspect shop reply without trading")
                precondition(journal.selected != nil)
                journal.touchLookup = false
                try checkPanel(true, "release lookup")
            }
            click(245, 102) // Satchel dialogue choice just above 再见.
            let shopTop = try checkPanel(true, "trade through dialogue")
            for x in [540, 260] {
                click(CGFloat(x), shopTop - 90)
                try checkPanel(true, x == 540 ? "sell tab" : "buy tab")
                let rep = host.bitmapImageRepForCachingDisplay(in: bounds)!
                host.cacheDisplay(in: bounds, to: rep)
                let pixel = rep.colorAt(x: (x-70)*rep.pixelsWide/800,
                                        y: Int((690-shopTop)*CGFloat(rep.pixelsHigh)/600))!
                precondition(pixel.usingColorSpace(.sRGB)!.redComponent < 0.5)
            }
            key("\u{1b}", 53)
            try checkPanel(true, "back from trade")
            click(245, 46) // The footer is now a single goodbye action.
            try checkPanel(false, "end conversation")
        }
        print("Repeated native inventory, conversation and shop dismissal OK.")
        key("e", 14)
        try checkPanel(true, "talk before night")
        clock.jump(to: .night)
        try checkPanel(false, "merchant leaves at night")

        var village = studio.world.maps[0]
        village.spawn = JadeCell(3, 13)
        host = NSHostingView(rootView: JadePlayView(world: studio.world, art: studio.art, start: village,
                                                  touch: false, journal: journal))
        window.contentView = host
        window.setContentSize(bounds.size)
        host.layoutSubtreeIfNeeded()
        window.makeFirstResponder(host)
        try checkPanel(false, "village layout")
        let camera = JadeCamera(view: bounds.size, map: village, point: village.spawn.centre)
        let board = village.objects.first { $0.asset == "s_notice_board" }!
        let face = board.bounds(studio.art.entries[board.asset]!)
        journal.touchLookup = true
        try checkPanel(false, "map lookup")
        let target = CGPoint(x: camera.origin.x + face.midX * camera.scale, y: bounds.height - camera.origin.y - face.midY * camera.scale)
        let hitView = host.hitTest(target)
        click(target.x, target.y, flags: .command)
        try checkPanel(false, "notice board")
        precondition(journal.selected?.chinese == "公告栏", "Expected board at \(face), camera \(camera); got \(String(describing: journal.selected)), hit \(String(describing: hitView)), active \(journal.active)")
        journal.touchLookup = false
        key("f", 3)
        try checkPanel(false, "harvest")
        key("f", 3)
        let inventoryTop = try checkPanel(true, "empty soil opens seed list")
        click(245, inventoryTop - 150) // Tap the first seed slot, not just its Select label.
        try checkPanel(false, "select leek seed")
        let tile = JadeCell(3, 14).centre
        click(camera.origin.x + tile.x * camera.scale, bounds.height - camera.origin.y - tile.y * camera.scale)
        try checkPanel(false, "click plot")
        key("\u{1b}", 53) // Clear any unspent seed so a missed click would reopen inventory.
        key("f", 3)
        try checkPanel(false, "growing plot cannot be replanted")
        print("Native harvest, seed selection, planting via map click and growing plot OK.")

        host = NSHostingView(rootView: JadePlayView(world: studio.world, art: studio.art, start: map,
                                                   clock: JadeClock(start: .midday), touch: true))
        window.contentView = host
        window.setContentSize(bounds.size)
        host.layoutSubtreeIfNeeded()
        window.makeFirstResponder(host)
        try checkPanel(false, "touch layout")
        click(37, 569)
        try checkPanel(true, "touch satchel")
        key("i", 34)
        try checkPanel(false, "touch satchel dismissed")
        click(730, 78)
        try checkPanel(true, "glass talk button")
        print("Touch inventory and glass conversation controls OK.")

        var completed = JadeBag()
        _ = completed.questReply("liAsk", npc: .questGuest("李明"), after: nil)
        for name in JadeQuest.problems.keys { _ = completed.inspect(name) }
        let carpenter = JadeCharacter.questGuest("周建国")
        _ = completed.questReply("zhouAsk", npc: carpenter, after: nil)
        _ = completed.questReply("newAsk", npc: carpenter, after: "zhou")
        _ = completed.questReply("payAsk", npc: carpenter, after: nil)
        _ = completed.questReply("meiAsk", npc: .questGuest("王梅"), after: nil)
        completed.furnish()
        let garden = JadeQuestMaps(art: studio.art).yard
        completed.select(.leek)
        for time in [0.0, JadeCrop.leek.duration] {
            try completed.tend(JadeCell(9,6), in: garden, player: JadeWalker(in: garden), art: studio.art, now: time)
        }
        precondition(completed.questReply("harvestAsk", npc: .questGuest("王梅"), after: nil) == "gift")
        let shelf = JadePlayPanel(npc: nil)
        shelf.collectibles = true
        let books = NSHostingView(rootView: JadeConversationView(panel: shelf, art: studio.art, bag: .constant(completed),
            back: {
                if shelf.reading != nil { shelf.reading = nil } else { shelf.showingBooks = false }
            }, close: {}, showShortcuts: true))
        window.contentView = books
        window.setContentSize(bounds.size)
        books.layoutSubtreeIfNeeded()
        func pressBook(_ x: CGFloat, _ y: CGFloat) {
            click(x, y)
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.08))
            books.layoutSubtreeIfNeeded()
        }
        pressBook(230, 460)
        precondition(shelf.showingBooks && shelf.reading == nil)
        pressBook(230, 415)
        precondition(shelf.reading == .teaHouse)
        pressBook(550, 100)
        precondition(shelf.page == 1)
        pressBook(250, 100)
        precondition(shelf.page == 0)
        pressBook(400, 49)
        precondition(shelf.reading == nil && shelf.showingBooks)
        pressBook(400, 49)
        precondition(!shelf.showingBooks)
        print("Native collectibles, empty and populated bookshelves, paging and back navigation OK.")

        // Exercise the two-column layout with real pointer presses and a live ledger.
        let shop = JadePlayPanel(npc: studio.world.characters[0])
        shop.shopping = true
        var ledger = JadeBag()
        let counter = NSHostingView(rootView: JadeConversationView(panel: shop, art: studio.art,
            bag: Binding(get: { ledger }, set: { ledger = $0 }), back: {}, close: {}))
        window.contentView = counter
        window.setContentSize(bounds.size)
        counter.layoutSubtreeIfNeeded()
        click(334, 397)
        guard ledger.count(.leek) == 3, ledger.coins == 94 else { throw JadeIssue("Buy button missed") }
        click(540, 490)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        click(334, 397)
        guard ledger.count(.leek) == 2, ledger.coins == 98 else { throw JadeIssue("Sell button missed") }
        print("Buy and sell buttons updated quantities and gold.")
    }

    static func checkSpeech() throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SpeechFixture.self]
        let api = ElevenVoiceAPI(session: URLSession(configuration: configuration))
        let cache = DialogueCache(directory: directory)
        let clip = ElevenVoiceAPI.Clip(id: "one", speed: 1, text: "你好！")
        var result: Result<Void, Error>?
        Task {
            do {
                async let a = cache.audio(clip, key: "fixture", api: api)
                async let b = cache.audio(clip, key: "fixture", api: api)
                let (first, second) = try await (a, b)
                precondition(first == second && SpeechFixture.requests == 1)
                let reopened = DialogueCache(directory: directory, limit: first.count * 2)
                let replay = try await reopened.audio(clip, key: "", api: api)
                precondition(replay == first && SpeechFixture.requests == 1)
                for changed in [ElevenVoiceAPI.Clip(id: "two", speed: 1, text: clip.text),
                                .init(id: clip.id, speed: 0.9, text: clip.text),
                                .init(id: clip.id, speed: 1, text: "再见！")] {
                    _ = try await reopened.audio(changed, key: "fixture", api: api)
                }
                let entries = try FileManager.default.contentsOfDirectory(atPath: directory.path)
                precondition(SpeechFixture.requests == 4 && entries.count == 2)
                let account = VoiceAccount(configured: "fixture") { _ in
                    [.init(id: "restricted", name: "Jade", labels: nil, category: "professional"),
                     .init(id: "old", name: "Jessica", labels: nil, category: "premade"),
                     .init(id: "new", name: "Bella - Warm", labels: nil, category: "premade")]
                }
                account.load()
                while account.loading { await Task.yield() }
                let lin = JadeCharacter(name: "林小雨", voiceID: "restricted")
                let replacement = account.replacement(for: lin, in: [lin])
                precondition(replacement?.id == "new" && replacement?.model == "eleven_v3")
                let restricted = ElevenVoiceAPI.Clip(id: "restricted", speed: 1, text: "喝茶吗？")
                for _ in 0..<2 {
                    let bytes = try await account.audio(restricted, replacement: replacement, cache: reopened, api: api)
                    precondition(bytes == first && account.libraryRestricted && SpeechFixture.requests == 6)
                }
                _ = try await reopened.audio(.init(id: "new", speed: 1, text: restricted.text), key: "fixture", api: api)
                precondition(SpeechFixture.requests == 7)
                result = .success(())
            } catch { result = .failure(error) }
        }
        let deadline = Date(timeIntervalSinceNow: 5)
        while result == nil && Date() < deadline { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01)) }
        guard let result else { throw JadeIssue("Speech cache test timed out") }
        try result.get()
        print("Speech: simultaneous requests, offline replay, text/voice/speed changes and eviction OK.")
    }

    static func checkEditableCottage(_ art: JadeArt, _ bundle: Bundle) throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let path = root.appending(path: "Village.jade.json")
        let original = try StarterWorld.anji(art, bundle: bundle)
        try original.write(path)
        let suite = "cottage.\(UUID())"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let editor = Studio(art: art, world: original, defaults: defaults, progressDirectory: root)
        // Simulate a pre-editor save with a collected stick and the player in the yard.
        editor.url = path
        editor.togglePlay()
        let legacy = editor.playSession!
        var maps = legacy.home!
        legacy.player = JadeWalker(in: maps.yard)
        let picked = maps.yard.objects.first { $0.material == "木棍" }!
        legacy.player.point = picked.point
        precondition(legacy.bag.pickUp(picked, player: legacy.player, map: &maps.yard))
        legacy.home = maps
        editor.togglePlay()
        editor.load(path)
        let yardID = maps.yard.id, roomID = maps.cottage.id
        precondition(editor.world.maps.count == original.maps.count + 2)
        editor.switchMap(yardID)
        let sticks = editor.map.objects.filter { $0.material == "木棍" }
        precondition(sticks.count == 6)
        let stick = sticks[1]
        precondition(editor.hit(CGPoint(x: stick.point.x, y: stick.point.y-6))?.id == stick.id)
        editor.selection = [stick.id]
        editor.move([stick], by: CGPoint(x: 24, y: 0), quantize: true)
        editor.choose("n_stick_fork")
        editor.place(at: JadeCell(6, 11).centre)
        let added = editor.map.objects.last!
        precondition(added.material == "木棍")
        editor.switchMap(roomID)
        let seat = editor.map.objects.first { $0.asset == "i_broken_chair" }!
        editor.selection = [seat.id]
        editor.move([seat], by: CGPoint(x: -24, y: 0), quantize: true)
        editor.edit { $0.name = "Edited cottage" }
        precondition(editor.flush())
        let before = editor.world
        editor.load(path)
        precondition(editor.world == before)
        let published = try before.publication(art: art)
        precondition(JadeQuestMaps(world: published)?.cottage.name == "Edited cottage")
        for _ in 0..<2 {
            editor.togglePlay()
            let run = editor.playSession!
            var pair = run.home!
            precondition(run.player.mapID == yardID && run.bag.quest.sticks == 1)
            precondition(pair.yard.objects.filter { $0.material == "木棍" }.count == 6)
            precondition(pair.yard.objects.contains { $0.id == stick.id && $0.point.x == stick.point.x+24 })
            precondition(pair.yard.objects.contains { $0.id == added.id })
            precondition(run.project.maps.count == before.maps.count && run.checkpoint().home == nil)
            pair.furnish(new: false, art: art)
            precondition(pair.cottage.objects.contains { $0.id == seat.id && $0.asset == "i_chair_right" && $0.point.x == seat.point.x-24 })
            editor.togglePlay()
            precondition(editor.world == before)
        }
        print("Editable cottage and yard: migration, pickup positions, chair, save, publish and resume OK.")
    }

    static func checkQuest(_ art: JadeArt) throws {
        let book = JadeBook.teaHouse
        precondition(!book.unlocked(in: JadeQuest()))
        let reader = JadePlayPanel(npc: nil)
        reader.collectibles = true
        reader.reading = book
        reader.turnPage(-1)
        precondition(reader.page == 0)
        for _ in book.pages { reader.turnPage(1) }
        precondition(reader.page == book.pages.count - 1)
        reader.turnPage(-1)
        precondition(reader.page == book.pages.count - 2)
        reader.reading = nil
        precondition(reader.page == 0)
        let reading = book.pages.flatMap(\.lines) + [JadeQuestScript.line("gift"), JadeQuestScript.line("harvestAsk")]
        precondition(reading.allSatisfy { !$0.english.isEmpty && !$0.pinyin.isEmpty })
        let missingWords = Set(reading.flatMap { JadeLexicon.segments($0.text) }.filter {
            $0.english == nil && $0.text.range(of: #"[一-鿿]"#, options: .regularExpression) != nil
        }.map(\.text))
        precondition(missingWords.isEmpty, "Unknown book words: \(missingWords)")
        let li = JadeCharacter.questGuest("李明"), zhou = JadeCharacter.questGuest("周建国")
        let mei = JadeCharacter.questGuest("王梅")
        let maps = JadeQuestMaps(art: art)
        precondition(maps.cottage.damage(at: JadeCell(4, 0)) == "墙壁")
        precondition(maps.cottage.damage(at: JadeCell(3, 3)) == "地板")
        precondition(maps.cottage.damage(at: maps.cottage.spawn) == nil)
        let world = StarterWorld.make(art)
        let session = JadePlaySession(world: world, start: world.maps[0])
        session.connectCottage(art: art)
        let village = session.project.maps[0]
        let house = session.home!
        let trail = village.gates.first { $0.destination == house.yard.id }!
        precondition(village.gates.count == world.maps[0].gates.count + 1)
        for (source, target, direction) in [(village, house.yard, 1), (house.yard, house.cottage, -1),
                                            (house.cottage, house.yard, 1), (house.yard, village, 1)] {
            let gate = source.gates.first { $0.destination == target.id }!
            var walker = JadeWalker(in: source)
            walker.point = JadeCell(gate.cell.x, gate.cell.y - direction).centre
            for _ in 0..<6 where walker.mapID == source.id {
                walker.step(in: session.project, direction: CGPoint(x: 0, y: direction), seconds: 0.05, residents: [])
            }
            precondition(walker.mapID == target.id && target.standable(walker.point), "Blocked \(source.name) → \(target.name)")
        }
        precondition(trail.cell.y == village.rows-1 && village[trail.cell].surface == "path")
        var pickupMap = house.yard
        let stick = pickupMap.objects.first { $0.material == "木棍" }!
        var gatherer = JadeWalker(in: pickupMap)
        precondition(!session.bag.pickUp(stick, player: gatherer, map: &pickupMap))
        gatherer.point = stick.point
        precondition(session.bag.pickUp(stick, player: gatherer, map: &pickupMap))
        precondition(!session.bag.pickUp(stick, player: gatherer, map: &pickupMap))
        precondition(session.bag.quest.sticks == 1 && session.bag.quest.stage == .li)
        for map in [maps.cottage, maps.yard] {
            var walker = JadeWalker(in: map)
            var queue = [map.spawn], seen: Set<JadeCell> = [map.spawn], reachable: Set<UUID> = []
            while let c = queue.popLast() {
                walker.point = c.centre
                if let item = walker.nearby(in: map) { reachable.insert(item.id) }
                for next in [JadeCell(c.x+1,c.y), JadeCell(c.x-1,c.y), JadeCell(c.x,c.y+1), JadeCell(c.x,c.y-1)]
                    where !seen.contains(next) && map.canWalk(from: c, to: next) {
                    seen.insert(next)
                    queue.append(next)
                }
            }
            for object in map.objects where !object.interaction.isEmpty {
                precondition(reachable.contains(object.id), "Can't reach \(object.interaction) at \(object.point)")
            }
            if map.id == maps.yard.id { precondition(maps.visitorCells.allSatisfy { seen.contains($0) }) }
        }
        for plan in [JadeQuest.Plan.repair, .new, .work] {
            var bag = JadeBag()
            precondition(bag.quest.tracker.count == 1 && bag.inspect("床") == nil)
            precondition(bag.quest.nextSpeaker == li.questName)
            precondition(bag.questReply("liAsk", npc: li, after: nil) == "li")
            precondition(bag.quest.nextSpeaker == nil)
            for name in ["椅子", "椅子", "桌子", "墙壁"] { precondition(bag.inspect(name) != nil) }
            precondition(bag.quest.inspected.count == 3 && bag.quest.stage == .inspect)
            precondition(bag.quest.observation("地板") == "floor" && !bag.quest.inspected.contains("地板"))
            precondition(bag.inspect("床") == "bed" && bag.quest.stage == .inspect)
            precondition(bag.inspect("地板") == "floor" && bag.quest.stage == .consult)
            precondition(bag.quest.nextSpeaker == zhou.questName)
            precondition(bag.questReply("zhouAsk", npc: zhou, after: nil) == "zhou")
            precondition(bag.questReply(plan.rawValue + "Ask", npc: zhou, after: "zhou") == plan.rawValue)
            if plan != .new {
                precondition(bag.collect("竹子"))
                precondition(bag.questReply("bambooAsk", npc: zhou, after: nil) == "bamboo")
                precondition(bag.questReply("deliverAsk", npc: zhou, after: nil) == nil)
                for _ in 0..<plan.sticks {
                    precondition(bag.quest.nextSpeaker == nil)
                    precondition(bag.collect("木棍"))
                }
            }
            precondition(bag.quest.nextSpeaker == zhou.questName)
            precondition(bag.collect("木棍"))
            let action = plan == .new ? "payAsk" : "deliverAsk"
            precondition(bag.questReply(action, npc: zhou, after: nil) == "ready")
            precondition(bag.quest.sticks == 1)
            precondition(bag.questReply(action, npc: zhou, after: nil) == nil && bag.coins == 100 - plan.price)
            precondition(bag.quest.nextSpeaker == mei.questName)
            precondition(bag.questReply("meiAsk", npc: mei, after: nil) == "mei")
            precondition(bag.quest.nextSpeaker == nil)
            let words = bag.quest.notes.flatMap { JadeLexicon.segments(JadeQuestScript.line($0).text) }
            let available = Set(words.filter { $0.english != nil }.map(\.text))
            let missing = Set(JadeQuest.vocabulary).subtracting(available)
            precondition(missing.isEmpty, "Missing quest vocabulary: \(missing)")
            let labels = bag.quest.tracker + [
                "小屋空了很久，院子里长满了草。把这间旧屋收拾好，在安吉安顿下来。",
                "安顿下来 主线 已完成 进行中 进度 奖励 金币 经验 盆栽 解锁园艺，可以和王梅交易。生词 对话记录 返回",
                "在院子的耕地上播种。", JadeQuestScript.line("done").text, JadeQuestScript.line("poor").text
            ]
            let all = words + labels.flatMap { JadeLexicon.segments($0) }
            let unknown = Set(all.filter { $0.english == nil && $0.text.range(of: #"[一-鿿]"#, options: .regularExpression) != nil }.map(\.text))
            precondition(unknown.isEmpty, "Unknown quest words: \(unknown)")
            let farm = plan == .work ? JadeQuestMaps(art: art).yard : maps.yard
            let farmer = JadeWalker(in: farm)
            let original = bag.count(.leek)
            if plan != .work { bag.furnish() }
            bag.select(.leek)
            try bag.tend(JadeCell(9,6), in: farm, player: farmer, art: art, now: 0)
            precondition(!bag.quest.complete && bag.quest.nextSpeaker == nil)
            precondition(bag.questReply("harvestAsk", npc: mei, after: nil) == nil)
            try bag.tend(JadeCell(9,6), in: farm, player: farmer, art: art, now: JadeCrop.leek.duration)
            if plan == .work { bag.furnish() }
            precondition(bag.quest.nextSpeaker == mei.questName && !bag.quest.complete)
            precondition(bag.questReply("harvestAsk", npc: zhou, after: nil) == nil)
            bag = try JSONDecoder().decode(JadeBag.self, from: JSONEncoder().encode(bag))
            var sold = bag
            try sold.trade(mei.offers.first { $0.item == .leek }!, at: mei, buying: false)
            precondition(sold.quest.nextSpeaker == nil && sold.questReply("harvestAsk", npc: mei, after: nil) == nil)
            precondition(bag.questReply("harvestAsk", npc: mei, after: nil) == "gift")
            precondition(bag.count(.leek) == original && bag.questReply("harvestAsk", npc: mei, after: nil) == nil)
            precondition(bag.quest.complete && bag.quest.xp == 100 && bag.coins == 200 - plan.price)
            let saved = try JSONDecoder().decode(JadeBag.self, from: JSONEncoder().encode(bag))
            precondition(book.unlocked(in: saved.quest) && saved.quest.notes.filter { $0 == "gift" }.count == 1)
            var house = maps
            house.furnish(new: plan == .new, art: art)
            house.decorate(art: art)
            precondition(house.cottage.objects.contains { $0.asset == "n_pot_peony" })
        }
        print("Quest: cottage and yard reachability, three paths, corrections, vocabulary and one-time rewards OK.")
    }

    static func checkCharacters(_ project: JadeWorld, _ art: JadeArt, _ output: URL) throws {
        let tea = project.maps[1], mei = project.characters[0]
        precondition(mei.schedule.count == 3 && mei.shopEnabled && mei.offers.count == 8)
        precondition(mei.appearance.sprite().width == 26 && mei.appearance.sprite().height == 40)
        precondition(project.residents(in: tea, time: .night).isEmpty)
        let resident = project.residents(in: tea, time: .midday)[0]
        precondition(resident.cell == JadeCell(8, 5))
        var walker = JadeWalker(in: tea)
        precondition(walker.nearbyCharacter(in: project) == nil)
        for _ in 0..<70 { walker.step(in: project, direction: CGPoint(x: 0, y: -1), seconds: 1/60) }
        precondition(walker.nearbyCharacter(in: project) == mei && walker.point.y >= resident.point.y + 12)
        precondition(walker.nearbyCharacter(in: project, time: .night) == nil)
        for _ in 0..<16 { walker.step(in: project, direction: CGPoint(x: 0, y: -1), seconds: 1/60, time: .night) }
        precondition(walker.point.y < resident.point.y)

        let studio = Studio(art: art, world: project)
        var npc = JadeCharacter(name: "小兰")
        npc.appearance.hair = .braids
        npc.speed = 1.12
        try studio.saveCharacter(npc)
        studio.switchMap(tea.id)
        studio.placeCharacter(npc.id, at: tea.spawn, quietly: true)
        studio.placeCharacter(npc.id, at: resident.cell, quietly: true)
        precondition(studio.world.characters.last?.schedule.isEmpty == true)
        studio.placeCharacter(npc.id, at: JadeCell(8, 6), scope: .day)
        precondition(studio.residents.count == 2)
        studio.deleteSelection()
        precondition(studio.residents.count == 1)
        studio.undo()
        precondition(studio.residents.count == 2)
        studio.switchMap(project.maps[2].id)
        studio.placeCharacter(npc.id, at: JadeCell(6, 8), scope: .always)
        precondition(studio.residents.count == 1)
        let published = try studio.world.publication(art: art)
        precondition(published.characters == [mei])
        studio.removeMap(project.maps[2].id)
        precondition(studio.world.characters.last?.schedule.isEmpty == true)
        studio.undo()
        let path = output.appending(path: "Cast.jade.json")
        try studio.world.write(path)
        let restored = try JadeWorld.read(path, art: art)
        precondition(restored == studio.world)
        var bad = mei
        bad.dialogue[0].parentID = bad.dialogue[0].id
        precondition((try? bad.validate()) == nil)
        bad = mei
        bad.removeBranch(mei.dialogue[0].id)
        precondition(bad.dialogue.count == mei.dialogue.count - 2)

        var bag = JadeBag()
        for offer in mei.offers {
            let before = bag.coins, owned = bag.count(offer.item)
            try bag.trade(offer, at: mei, buying: true)
            precondition(bag.coins == before - offer.price && bag.count(offer.item) == owned + 1)
            precondition(bag.remaining(offer, at: mei) == offer.stock - 1)
            try bag.trade(offer, at: mei, buying: false)
            precondition(bag.coins == before - offer.price + offer.payout && bag.count(offer.item) == owned)
            precondition(bag.remaining(offer, at: mei) == offer.stock)
        }
        var merchant = mei
        merchant.id = UUID()
        merchant.offers[0].stock = 1
        merchant.offers[0].buyLimit = 1
        let offer = merchant.offers[0]
        try bag.trade(offer, at: merchant, buying: true)
        precondition((try? bag.trade(offer, at: merchant, buying: true)) == nil)
        try bag.trade(offer, at: merchant, buying: false)
        let balance = bag.coins
        precondition((try? bag.trade(offer, at: merchant, buying: false)) == nil)
        merchant.offers[0].price = 110
        precondition((try? bag.trade(merchant.offers[0], at: merchant, buying: true)) == nil)
        merchant.offers[0].buys = false
        precondition((try? bag.trade(merchant.offers[0], at: merchant, buying: false)) == nil)
        precondition(bag.coins == balance && JadeBag().coins == 100)
        print("NPC shifts, walking, dialogue branches, placement, trade limits, draft filtering and save round trip OK.")
    }

    static func checkFarming(_ world: JadeWorld, _ art: JadeArt, _ output: URL) throws {
        let start = 1_000.0
        let village = world.maps[0], merchant = world.characters[0]
        var bag = JadeBag(world: world, now: start)
        var gardener = JadeWalker(in: village)
        let spot = JadeCell(3, 14)
        gardener.point = JadeCell(3, 13).centre
        precondition(gardener.plot(in: village) == spot)
        let cabbage = bag.count(.cabbage)
        try bag.tend(spot, in: village, player: gardener, art: art, now: start)
        precondition(bag.count(.cabbage) == cabbage + 1 && bag.plant(in: village, at: spot) == nil)
        precondition(bag.fields[village.id]!.replaced.count == 24)
        precondition(village.objects.contains { $0.point == spot.base && $0.asset == "n_crop_napa" })
        bag.select(.carrot)
        try bag.tend(spot, in: village, player: gardener, art: art, now: start)
        precondition(bag.selectedSeed == nil && bag.count(.carrotSeed) == 0)
        let offer = merchant.offers.first { $0.item == .carrotSeed }!
        try bag.trade(offer, at: merchant, buying: true)
        bag.select(.carrot)
        try bag.trade(offer, at: merchant, buying: false)
        precondition(bag.selectedSeed == nil)

        var map = JadeMap("Farm", columns: 5, rows: 4, base: "soil")
        let target = JadeCell(2, 2)
        map.spawn = JadeCell(2, 1)
        map[map.spawn].surface = "grass"
        map[JadeCell(1, 1)].height = 1
        map[JadeCell(3, 1)].blocked = true
        let walker = JadeWalker(in: map)
        bag.select(.leek)
        for invalid in [map.spawn, JadeCell(1, 1), JadeCell(3, 1), JadeCell(2, 3), JadeCell(-1, 1)] {
            precondition((try? bag.tend(invalid, in: map, player: walker, art: art, now: start)) == nil)
        }
        precondition(bag.count(.leekSeed) == 1 && bag.selectedSeed == .leek)
        precondition(Set(JadeCrop.allCases.map(\.minutes)).count == 4)
        var preview = JadeMap("Growth", columns: 5, rows: 4, base: "soil")
        for (row, crop) in JadeCrop.allCases.enumerated() {
            bag.select(crop)
            let before = bag.count(crop.produce)
            if crop == .carrot {
                precondition(bag.selectedSeed == nil)
                try bag.trade(offer, at: merchant, buying: true)
                bag.select(.carrot)
            }
            try bag.tend(target, in: map, player: walker, art: art, now: start)
            let plant = bag.plant(in: map, at: target)!
            precondition(bag.count(crop.seed) == 0 && bag.selectedSeed == nil)
            precondition(plant.crop == crop && bag.plant(in: village, at: spot)?.crop == .carrot)
            let ready = start + crop.duration
            for stage in 0...4 {
                let now = start + Double(stage) * crop.duration / 4
                precondition(plant.stage(at: now) == stage)
                precondition(plant.remaining(at: now) == Int(ready-now))
                let asset = art.entries[crop.asset(stage)]!
                preview.objects.append(JadeObject(asset, at: JadeCell(stage, row).base))
            }
            precondition((try? bag.tend(target, in: map, player: walker, art: art, now: ready-0.01)) == nil)
            precondition(bag.count(crop.produce) == before)
            try bag.tend(target, in: map, player: walker, art: art, now: ready)
            precondition(bag.count(crop.produce) == before+1 && bag.plant(in: map, at: target) == nil)
            precondition((try? bag.tend(target, in: map, player: walker, art: art, now: ready)) == nil)
        }
        let w = preview.columns * jadeUnit * 4, h = preview.rows * jadeUnit * 4
        let cg = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4,
                           space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        cg.translateBy(x: 0, y: CGFloat(h))
        cg.scaleBy(x: 4, y: -4)
        let field = JadeField(map: preview, now: start)
        precondition(field.plants.count == 20)
        JadeRenderer.draw(preview, in: cg, art: art, seconds: start, time: .midday, field: field)
        try NSBitmapImageRep(cgImage: cg.makeImage()!).representation(using: .png, properties: [:])!
            .write(to: output.appending(path: "JadeCrops.png"))
        print("Soil and reach checks, all 20 stages, map isolation, trading, harvest and replanting OK.")
    }

    static func checkMargins(_ art: JadeArt) throws {
        var map = JadeMap("Fringe", columns: 16, rows: 10)
        map.published = true
        map.wind = .still
        let studio = Studio(art: art, world: JadeWorld(name: map.name, map: map))
        let cell = JadeCell(6, 16)
        studio.choose("n_giant_bamboo_jade")
        studio.place(at: cell.centre)
        let tree = studio.selectedObjects[0]
        precondition(tree.point == cell.base && tree.footprint.intersection(map.bounds).isEmpty)
        precondition(studio.hit(cell.centre)?.id == tree.id && studio.hit(tree.point)?.id == tree.id)
        precondition(studio.hit(CGPoint(x: tree.point.x-73, y: tree.point.y-14)) == nil)
        studio.locked.insert(.nature)
        precondition(studio.hit(cell.centre) == nil)
        studio.locked.remove(.nature)
        let release = try studio.world.publication(art: art)
        let restored = try JSONDecoder().decode(JadeWorld.self, from: JSONEncoder().encode(release))
        try restored.checkStructure(art: art)
        precondition(restored.maps[0] == studio.map && !studio.map.standable(cell.centre))
        let blank = bitmap(map, art: art, time: .midday, seconds: 0)
        let scene = bitmap(studio.map, art: art, time: .midday, seconds: 0)
        precondition((blank.dataProvider!.data! as Data) != (scene.dataProvider!.data! as Data))
        // Draw into a larger viewport, not just an already-cropped map bitmap.
        let w = scene.width, h = scene.height + 220
        let cg = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4,
                           space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: JadeGround.bitmapInfo)!
        cg.translateBy(x: 0, y: CGFloat(h))
        cg.scaleBy(x: 1, y: -1)
        for time in JadeTime.allCases {
            JadeRenderer.draw(studio.map, in: cg, art: art, seconds: 0, time: time)
            withExtendedLifetime(cg) {
                let pixels = cg.data!.assumingMemoryBound(to: UInt32.self)
                precondition((scene.height*w..<h*w).allSatisfy { pixels[$0] == 0 }, "Editor margin leaked into play")
            }
        }
        studio.createPrefab("Fringe")
        studio.stampPrefab(studio.world.prefabs[0].id)
        studio.place(at: JadeCell(-1, 9).centre)
        precondition(studio.map.objects.last?.point == JadeCell(-1,9).base)
        studio.move(studio.selectedObjects, by: CGPoint(x: -1, y: 0), quantize: false)
        precondition(studio.map.objects.last?.point.x == -13)
        studio.choose("water")
        studio.paint([cell], at: cell.centre, option: false)
        precondition(studio.map.tiles == map.tiles)
        print("Peeking sprites, clipped play in all lighting modes, prefab, nudging and publication OK.")
    }

    static func checkEditing(_ art: JadeArt, _ output: URL) throws {
        let blank = JadeMap("Test", columns: 12, rows: 9)
        let original = JadeWorld(name: "Test", map: blank)
        let studio = Studio(art: art, world: original)
        studio.choose("water")
        studio.begin()
        for y in 0..<9 { studio.paint([JadeCell(3, y)], at: .zero, option: false) }
        studio.finish()
        precondition(studio.history.count == 1)
        precondition(studio.map.flood(at: JadeCell(0, 2), replacingWith: "stone").count == 27)
        studio.undo()
        precondition(studio.world == original)
        studio.undo(redo: true)
        precondition(!studio.map.standable(JadeCell(3, 2).centre))
        studio.use(.collision)
        studio.passage = .allow
        studio.paint([JadeCell(3, 2)], at: .zero, option: false)
        precondition(studio.map.standable(JadeCell(3, 2).centre))
        studio.choose("n_cherry")
        studio.place(at: JadeCell(4, 4).centre)
        studio.createPrefab("Garden")
        studio.stampPrefab(studio.world.prefabs[0].id)
        studio.place(at: JadeCell(8, 4).centre)
        precondition(studio.map.objects.count == 2 && Set(studio.map.objects.map(\.id)).count == 2)
        studio.editSelection { $0.flipped = true; $0.light = JadeLight() }
        precondition(!studio.map.objects[0].flipped && studio.map.objects[1].flipped)
        let duplicate = studio.map.duplicate()
        precondition(!duplicate.published && duplicate.id != studio.active)
        studio.add(duplicate)
        studio.connect(from: JadeCell(0,1), to: JadeCell(2,1))
        precondition(studio.gate?.columns == 3 && studio.gate?.destination == blank.id)
        let image = art.image("hero_down")!
        let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
        try studio.addSprites(sheet: png, name: "Custom", width: image.width, height: image.height / 2,
                              animation: true, fps: 6, destination: .decor, blocking: true, lit: true)
        precondition(studio.asset?.frames.count == 2)
        studio.place(at: JadeCell(5, 1).centre)
        studio.change { $0.maps[0].published = true }
        let release = try studio.world.publication(art: art)
        precondition(release.imports.isEmpty)
        let document = output.appending(path: "RoundTrip.jade.json")
        try studio.world.write(document)
        let restored = try JadeWorld.read(document, art: art)
        precondition(restored == studio.world)
        art.install([])
        print("Stroke coalescing, undo/redo, flood, collisions, prefab, duplication, gates and embedded imports OK.")
    }

    static func checkFurniture(_ art: JadeArt, _ output: URL) throws {
        var room = JadeMap("Furniture", columns: 18, rows: 15, base: "wood")
        room.interior = JadeInterior(wall: "a_inside_ivory", timber: .cedar)
        room.published = true
        room.spawn = JadeCell(8, 6) // Aisle between the middle two columns.
        let studio = Studio(art: art, world: JadeWorld(name: room.name, map: room))
        let families = studio.available.filter { $0.views != nil }
        for item in art.catalog where item.layer == .furniture && item.id != "i_bamboo" {
            precondition(item.views?.count == 4 && item.views!.contains(item.id), item.id)
        }
        for item in families {
            precondition(Set(item.views!).count == 4 && item.id == item.libraryID)
            for id in item.views! {
                let view = art.entries[id]!
                precondition(view.views == item.views && view.layer == item.layer && view.light == item.light)
                precondition(view.block.width <= CGFloat(view.width) && view.block.height <= CGFloat(view.height))
            }
        }
        precondition(families.filter { $0.id.contains("bed") }.count >= 10)
        studio.choose("i_bookcase")
        let cursor = CGPoint(x: 60, y: 45)
        let flush = studio.anchor(cursor)
        precondition(flush == CGPoint(x: 60, y: 58))
        precondition(studio.anchor(CGPoint(x: 60, y: 50)) == flush)
        precondition(studio.anchor(CGPoint(x: 73, y: 45)) == CGPoint(x: 72, y: 58))
        let between = CGPoint(x: 73, y: 109)
        studio.place(at: between)
        precondition(studio.map.objects[0].point == CGPoint(x: 72, y: 108))
        studio.move(studio.map.objects, by: CGPoint(x: 12, y: -12), quantize: true, cursor: CGPoint(x: 85, y: 97))
        precondition(studio.map.objects[0].point == CGPoint(x: 84, y: 96))
        studio.edit { $0.objects = [] }
        precondition(studio.anchor(CGPoint(x: 60, y: 29)) == CGPoint(x: 60, y: 48))
        studio.snap = false
        precondition(studio.anchor(cursor) == cursor)
        studio.snap = true
        studio.place(at: cursor)
        let original = studio.map.objects[0]
        precondition(original.point == flush && original.footprint.minY == 48)
        studio.turnFurniture(original, to: "i_bookcase__right")
        let side = studio.map.objects[0]
        precondition(side.id == original.id && side.block != original.block && side.footprint.minY == 48)
        studio.undo()
        precondition(studio.map.objects == [original])
        studio.edit { $0.objects = [] }
        for (row, id) in ["i_bookcase", "i_bed_bamboo", "i_double_bed_lotus", "i_bed_cloud", "i_canopy_bed"].enumerated() {
            for (col, view) in art.entries[id]!.views!.enumerated() {
                studio.choose(view)
                studio.place(at: CGPoint(x: 60 + col*96, y: row == 0 ? 45 : 48 + row*72 - 12))
            }
        }
        let sample = JadeCell(5, 3).centre
        func brightness(_ time: JadeTime) -> CGFloat {
            let rep = NSBitmapImageRep(cgImage: bitmap(studio.map, art: art, time: time, seconds: 0))
            let color = rep.colorAt(x: Int(sample.x), y: Int(sample.y))!.usingColorSpace(.sRGB)!
            return color.redComponent + color.greenComponent + color.blueComponent
        }
        precondition(studio.map.interior?.ambient == 0)
        let dark = brightness(.night)
        let daytime: [JadeTime] = [.morning, .midday, .golden]
        let baseline = daytime.map(brightness)
        studio.edit { $0.interior?.ambient = 0.75 }
        precondition(brightness(.night) > dark && daytime.map(brightness) == baseline)
        let world = try studio.world.publication(art: art)
        let url = output.appending(path: "Furniture.jade.json")
        try world.write(url)
        let restored = try JadeWorld.read(url, art: art)
        precondition(restored == world)
        try render(studio.map, art: art, time: .night, at: output.appending(path: "Furniture.png"))
        print("\(families.count) four-way furniture sets, wall snapping, rotation, ambient fill and publication OK.")
    }

    static func checkLegacyTeaHouse(_ project: JadeWorld, _ art: JadeArt, _ output: URL) throws {
        var legacy = project
        var tea = legacy.maps[1]
        tea.interior = nil
        tea.name = "Renamed café"
        for x in 0..<tea.columns {
            for y in 0...1 { tea[JadeCell(x,y)].blocked = true }
            tea.objects.append(JadeObject(art.entries["a_inside_plum"]!, at: JadeCell(x,1).base))
        }
        for y in 3...5 {
            tea.objects.append(JadeObject(art.entries["a_wall_tea"]!, at: JadeCell(7,y).base))
        }
        var fixture = JadeObject(art.entries["a_inside_plum"]!, at: JadeCell(4,9).base)
        fixture.interaction = "Hand-painted panel"
        tea.objects.append(fixture)
        legacy.maps[1] = tea
        let path = output.appending(path: "LegacyTeaHouse.jade.json")
        try legacy.write(path)
        let suite = "JadeChecks.\(UUID())"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let editor = Studio(art: art, world: project, defaults: defaults)
        editor.load(path)
        editor.switchMap(tea.id)
        let converted = editor.world
        let original = try JadeWorld.read(path, art: art)
        precondition(original == legacy && !editor.dirty)
        precondition(converted.maps[0] == legacy.maps[0] && converted.characters == legacy.characters)
        precondition(editor.map.interior == project.maps[1].interior && editor.map.gates == tea.gates)
        precondition(editor.map.objects == project.maps[1].objects + [fixture])
        precondition((3...5).allSatisfy { editor.map.partitionProfile(JadeCell(7,$0)) == .post })
        precondition(!editor.map.standable(JadeCell(2,1).centre) && editor.map.standable(tea.spawn.centre))
        editor.choose("a_inside_ivory")
        precondition(editor.drawingRoomWalls && !editor.stampingObjects)
        editor.begin()
        for y in 6...8 {
            let c = JadeCell(7,y)
            editor.paint([c], at: c.centre, option: false)
        }
        editor.finish()
        precondition((3...8).allSatisfy { editor.map.partitionProfile(JadeCell(7,$0)) == .post })
        editor.undo()
        precondition(editor.world == converted)
        editor.undo(redo: true)
        precondition(editor.flush())
        let saved = editor.world
        editor.load(path)
        precondition(editor.world == saved)
        print("Legacy Tea house: connected old and new strokes, preserved fixtures, undo and reopen OK.")
    }

    static func checkInteriors(_ art: JadeArt, _ output: URL) throws {
        let walls = art.catalog.filter { $0.isRoomWall && $0.id.hasPrefix("a_inside_") && $0.category != "Damaged walls" }
        precondition(art.entries["a_inside_ivory_broken"]?.isRoomWall == true)
        precondition(art.entries["wood_broken"]?.category == "Damaged floors")
        let floors = art.catalog.filter { $0.category == "Floors" && $0.id != JadeInterior.outside }
        precondition(walls.count == 12 && floors.count == 9)
        for asset in walls + floors {
            let worn = art.entries[asset.id + "_worn"]!
            precondition(worn.width == asset.width && worn.height == asset.height && worn.join == asset.join)
        }
        var room = JadeMap("Side rooms", columns: 22, rows: 12, base: "wood")
        room.published = true
        RoomPlan.wings.apply(to: &room)
        room.interior?.wall = "a_inside_ivory"
        room.interior?.timber = .walnut
        for y in 2...9 {
            for x in 0...4 { room[JadeCell(x,y)].surface = "rush" }
            for x in 17...21 { room[JadeCell(x,y)].surface = "parquet" }
        }
        for x in 0...4 { room[JadeCell(x,3)].wallFinish = "a_inside_mist" }
        for x in 17...21 { room[JadeCell(x,3)].wallFinish = "a_inside_tea" }
        let doorway = JadeCell(11,11)
        precondition(room.roomEdges(doorway) == 8)
        room.gates = [JadeGate(cell: doorway, destination: room.id, arrival: room.spawn)]
        precondition(room.roomEdges(doorway) == 0)
        precondition(!room.standable(JadeCell(1,1).centre) && !room.standable(JadeCell(2,3).centre))
        precondition(!room.standable(CGPoint(x: 6, y: 150)) && room.standable(CGPoint(x: 12, y: 150)))
        precondition(!room.standable(CGPoint(x: 245, y: 284)) && room.standable(CGPoint(x: 276, y: 284)))
        let studio = Studio(art: art, world: JadeWorld(name: "House", map: room))
        studio.category = "Walls"
        let library = LibraryPanel(studio: studio)
        let ids = Set(library.filtered.map(\.id))
        precondition(art.catalog.filter(\.isRoomWall).allSatisfy { ids.contains($0.id) })
        let panels = library.filtered
        precondition(panels.count == 38 && ids.contains("a_screen_grid") && ids.contains("a_inside_ivory_broken"))
        for panel in panels {
            var test = JadeMap("Finish", columns: 8, rows: 10, base: "wood")
            test.interior = JadeInterior()
            let brush = Studio(art: art, world: JadeWorld(name: "Finish", map: test))
            brush.choose(panel.id)
            precondition(brush.drawingRoomWalls)
            for y in 2...8 { brush.place(at: JadeCell(3,y).centre) }
            let door = JadeCell(3,5)
            brush.eraseRoomCell(door)
            let result = brush.map
            precondition(result.objects.isEmpty && result.standable(door.centre))
            precondition(result.canWalk(from: JadeCell(2,5), to: door) && result.canWalk(from: door, to: JadeCell(4,5)))
            for y in 2...8 where y != 5 {
                let c = JadeCell(3,y)
                precondition(result.partitionProfile(c) == .post && (result[c].wallFinish ?? result.interior!.wall) == panel.id)
            }
            brush.place(at: JadeCell(4,8).centre)
            precondition(brush.map.partitionProfile(JadeCell(3,8)) == .face)
            try brush.world.checkStructure(art: art)
        }
        for term in ["lotus", "pale oak", "lime wash", "walnut"] {
            studio.query = term
            precondition(library.filtered.contains(where: \.isRoomWall))
        }
        studio.query = ""
        studio.category = "All"
        studio.choose("wood")
        studio.use(.erase)
        let void = JadeCell(1, 0), edge = JadeCell(0, 6)
        studio.paint([void], at: void.centre, option: false)
        precondition(studio.map == room)
        studio.paint([edge], at: edge.centre, option: false)
        precondition(!studio.map.insideRoom(edge) && studio.map.roomEdges(JadeCell(1,6)) & 1 != 0)
        studio.undo()
        studio.choose("a_inside_tea")
        studio.use(.erase)
        let panel = JadeCell(7,1)
        studio.paint([panel], at: panel.centre, option: false)
        precondition(!studio.map.insideRoom(panel) && !studio.map.insideRoom(JadeCell(7,0)))
        studio.undo()
        precondition(studio.map == room)
        for dx in [-1, 1] {
            var player = JadeWalker(in: room)
            for _ in 0..<150 { player.step(in: studio.world, direction: CGPoint(x: dx, y: 0), seconds: 1/60) }
            precondition(dx < 0 ? player.point.x < 120 : player.point.x > 408)
        }
        let cache = JadeRenderer.TerrainCache()
        let before = cache.room(for: room, art: art)!
        studio.choose(JadeInterior.outside)
        let cut = JadeCell(9,0)
        studio.paint([cut], at: cut.centre, option: false)
        precondition(!before.matches(studio.map) && studio.map.wallBase(at: JadeCell(9,1)) == JadeCell(9,2))
        studio.undo()
        precondition(studio.map == room)
        studio.choose("a_inside_ivory_worn")
        studio.place(at: JadeCell(7,0).centre)
        precondition(studio.map[JadeCell(7,1)].wallFinish == "a_inside_ivory_worn" && studio.map.objects.isEmpty)
        studio.choose("wood_worn")
        studio.paint([JadeCell(8,8)], at: JadeCell(8,8).centre, option: false)
        for (key, x, y) in [("room_window_silk", 2, 2), ("room_hanging_knot", 8, 0),
                             ("room_window_panorama", 10, 0), ("room_hanging_shelf", 14, 1),
                             ("room_window_pearl", 18, 2), ("room_hanging_fan", 20, 3),
                             ("i_sofa_jade", 2, 5), ("i_rug_red", 2, 8), ("i_coffee_table", 2, 7),
                             ("i_bookcase", 7, 3), ("i_bonsai", 9, 3), ("i_fireplace", 12, 3),
                             ("i_tea_cabinet", 14, 3), ("i_floor_lamp", 6, 10), ("i_floor_lamp", 15, 10),
                             ("i_rug_jade", 19, 8), ("i_dumpling_table", 19, 7),
                             ("i_chair_left", 20, 7), ("i_chair_right", 18, 7)] {
            studio.choose(key)
            studio.place(at: JadeCell(x,y).centre)
        }
        precondition(studio.map.objects.first?.point == JadeCell(2,3).base)
        let world = try studio.world.publication(art: art)
        let url = output.appending(path: "SideRooms.jade.json")
        try world.write(url)
        let restored = try JadeWorld.read(url, art: art)
        precondition(restored == world)
        let scene = bitmap(studio.map, art: art, time: .midday, seconds: 0, cache: cache)
        let enlarged = CGContext(data: nil, width: scene.width*2, height: scene.height*2, bitsPerComponent: 8,
                                 bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: JadeGround.bitmapInfo)!
        enlarged.interpolationQuality = .none
        enlarged.draw(scene, in: CGRect(x: 0, y: 0, width: scene.width*2, height: scene.height*2))
        try NSBitmapImageRep(cgImage: enlarged.makeImage()!).representation(using: .png, properties: [:])!
            .write(to: output.appending(path: "SideRooms.png"))
        print("Room contour, walkable wings, rim collisions, gate opening, wall snapping, wear and publication OK.")
        try checkDrawnWalls(art, output)
    }

    static func checkDrawnWalls(_ art: JadeArt, _ output: URL) throws {
        var map = JadeMap("Hand drawn", columns: 22, rows: 15, base: "wood")
        RoomPlan.empty.apply(to: &map)
        map.published = true
        let studio = Studio(art: art, world: JadeWorld(name: "Hand drawn", map: map))
        studio.choose("a_inside_ivory")
        studio.use(.rectangle)
        let outline = (2...12).flatMap { y in (2...19).map { JadeCell($0,y) } }
        studio.paint(outline, at: .zero, option: false)
        studio.use(.fill)
        let floor = studio.map.flood(at: map.spawn, replacingWith: "wood")
        precondition(floor.count == 16 * 9)
        studio.paint(floor, at: .zero, option: false)
        precondition(studio.map.partitionProfile(JadeCell(8,2)) == .face)
        precondition(studio.map.partitionProfile(JadeCell(8,12)) == .sill)
        studio.choose("a_inside_tea")
        for y in 3...11 where y != 8 {
            studio.place(at: JadeCell(8,y).centre)
        }
        for x in 12...18 { studio.place(at: JadeCell(x,6).centre) }
        for y in 7...9 { studio.place(at: JadeCell(12,y).centre) }
        precondition(studio.map.objects.isEmpty && studio.map.standable(JadeCell(8,8).centre))
        precondition(!studio.map.standable(JadeCell(8,7).centre))
        precondition(studio.map.wallBase(at: JadeCell(13,6)) == JadeCell(13,6))
        studio.choose("room_window_silk")
        studio.place(at: JadeCell(5,2).centre)
        let world = try studio.world.publication(art: art)
        let url = output.appending(path: "DrawnWalls.jade.json")
        try world.write(url)
        let restored = try JadeWorld.read(url, art: art)
        precondition(restored == world)
        try render(restored.maps[0], art: art, time: .midday, at: output.appending(path: "DrawnWalls.png"))
        studio.choose("i_bookcase")
        for (x, edge, west) in [(67,72,true), (198,200,false), (211,208,true), (459,456,false)] {
            let cursor = CGPoint(x: x, y: 115)
            studio.place(at: cursor)
            let item = studio.map.objects.last!
            let rect = item.bounds(art.entries[item.asset]!)
            precondition((west ? rect.minX : rect.maxX) == CGFloat(edge))
            studio.turnFurniture(item, to: "i_bookcase__right")
            let rotated = studio.map.objects.last!.bounds(art.entries["i_bookcase__right"]!)
            precondition((west ? rotated.minX : rotated.maxX) == CGFloat(edge))
        }
        let overhang = CGRect(x: 180, y: 90, width: 34, height: 22)
        precondition(studio.map.roomClips(overhang)!.allSatisfy { $0.maxX == 200 })

        var divided = JadeMap("Partitions", columns: 20, rows: 15, base: "wood")
        divided.interior = JadeInterior()
        let rooms = Studio(art: art, world: JadeWorld(name: "Corners", map: divided))
        rooms.choose("a_inside_tea")
        for y in 2...14 where y != 9 { rooms.place(at: JadeCell(8,y).centre) }
        for x in 0...15 { rooms.place(at: JadeCell(x,6).centre) }
        for y in 7...10 { rooms.place(at: JadeCell(15,y).centre) }
        for x in 15...19 { rooms.place(at: JadeCell(x,10).centre) }
        rooms.choose("i_bookcase")
        for x in [2,198,212,478] { rooms.place(at: CGPoint(x: x,y: 88)) }
        precondition(rooms.map.objects.first!.bounds(art.entries["i_bookcase"]!).minX == 8)
        precondition(rooms.map.objects.last!.bounds(art.entries["i_bookcase"]!).maxX == 472)
        try render(rooms.map, art: art, time: .midday, at: output.appending(path: "Partitions.png"))
        // The recessed side wing in Home meets a painted divider, not
        // another painted panel. Check alpha without a floor hiding gaps.
        var wing = JadeMap("Side return", columns: 12, rows: 12, base: "wood")
        wing.interior = JadeInterior()
        for x in 0..<wing.columns where x < 5 || x > 9 {
            for y in 0..<2 { wing[JadeCell(x,y)].surface = JadeInterior.outside }
            wing[JadeCell(x,3)].wallFinish = "a_inside_ivory"
        }
        for y in 3...8 { wing[JadeCell(5,y)].partition = true }
        for y in [3,4,6,7] { wing[JadeCell(9,y)].partition = true }
        for x in 6...9 { wing[JadeCell(x,8)].partition = true }
        let w = Int(wing.bounds.width), h = Int(wing.bounds.height)
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 4*w,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)
        ctx.interpolationQuality = .none
        let drawing = JadeRoomDrawing(wing, style: wing.interior!, art: art)
        for front in [false, true] { drawing.draw(in: ctx, visible: wing.bounds, foreground: front) }
        let pixels = ctx.data!.assumingMemoryBound(to: UInt8.self)
        for y in 49..<96 {
            for x in 119..<136 { precondition(pixels[4*(w*y+x)+3] > 0, "Wing gap at \(x),\(y)") }
        }
        for y in 169..<216 {
            for x in 128..<144 { precondition(pixels[4*(w*y+x)+3] > 0, "Elbow gap at \(x),\(y)") }
        }
        // Plaster behind a broken upright makes the composite opaque too.
        // Check the timber pass by itself, in both directions, down to the floor.
        ctx.clear(wing.bounds)
        drawing.draw(in: ctx, visible: wing.bounds, foreground: true)
        for column in [5,9] {
            let start = column * jadeUnit + 8
            for y in 48..<120 {
                for x in start..<(start+8) {
                    precondition(pixels[4*(w*y+x)+3] == 255, "Exposed plaster at \(x),\(y)")
                }
            }
        }
        for y in 120..<144 {
            for x in 216..<240 { precondition(pixels[4*(w*y+x)+3] == 0, "Timber across doorway") }
        }
        let ends = art.catalog.filter { $0.id.hasPrefix("room_end_") }
        precondition(ends.count == 4 && ends.allSatisfy { $0.width == 8 && $0.height == 38 && $0.frames.count == 1 })
        print("Side snaps, both divider faces, rotated bounds and interior clipping OK.")
    }

    static func checkRoutines(_ art: JadeArt) throws {
        var village = JadeMap("Market", columns: 14, rows: 9)
        var house = JadeMap("Shop", columns: 8, rows: 9)
        village.spawn = JadeCell(2,7)
        for x in 1...12 { village[JadeCell(x,3)].surface = "path" }
        village[JadeCell(6,4)].blocked = true
        village[JadeCell(9,4)].height = 1
        let gate = JadeGate(cell: JadeCell(13,2), rows: 2, destination: house.id,
                            arrival: JadeCell(0,5), matchTiles: true, returnID: UUID())
        village.gates = [gate]
        house.gates = [gate.reverse(from: village.id)!]
        var world = JadeWorld(name: "Commute", map: village)
        world.maps.append(house)
        let studio = Studio(art: art, world: world)
        let npc = JadeCharacter(name: "小兰")
        try studio.saveCharacter(npc)
        precondition(studio.placementScope == .always && ShiftScope.allCases.first == .always)
        let home = JadeCell(1,4), stand = JadeCell(12,4), counter = JadeCell(5,6)
        studio.placeCharacter(npc.id, at: home, scope: studio.placementScope)
        precondition(studio.world.characters[0].schedule.count == 4)
        studio.placeCharacter(npc.id, at: stand, scope: .midday)
        studio.switchMap(house.id)
        studio.placeCharacter(npc.id, at: counter, scope: .golden)
        precondition(studio.map.time == .golden && studio.resident?.cell == counter)
        studio.placeCharacter(npc.id, at: JadeCell(3,7), scope: .night)
        precondition(studio.map.time == .night)
        studio.unplaceCharacter(npc.id)
        world = studio.world
        let authored = world
        var actor = JadeWalker(in: village)
        var routine = JadeRoutine(world, at: .morning)
        routine.change(to: .midday, in: world)
        func tick(_ count: Int, talking: UUID? = nil) {
            for _ in 0..<count { routine.advance(in: world, seconds: 1/60, player: actor, talkingTo: talking) }
        }
        tick(10)
        let walking = routine.residents(in: village.id)[0]
        let displacement = hypot(walking.point.x - home.centre.x, walking.point.y - home.centre.y)
        precondition(abs(displacement - 26.0 * 10 / 60) < 0.001)
        precondition(walking.point != home.centre && walking.point != stand.centre && walking.frame >= 0)
        actor.point = home.centre
        precondition(actor.nearbyCharacter(in: world, residents: [walking])?.id == npc.id)
        tick(20, talking: npc.id)
        precondition(routine.residents(in: village.id)[0].point == walking.point)
        actor.point = village.spawn.centre
        var pathTiles = Set<JadeCell>()
        for _ in 0..<900 {
            tick(1)
            let person = routine.residents(in: village.id)[0]
            precondition(village.standable(person.point) && village[person.cell].height == 0)
            if person.cell.y == 3 { pathTiles.insert(person.cell) }
        }
        precondition(pathTiles.count >= 10 && routine.residents(in: village.id)[0].point == stand.centre)
        routine.change(to: .golden, in: world)
        precondition(routine.residents(in: house.id).isEmpty)
        var entered = false
        for _ in 0..<600 {
            tick(1)
            let inside = routine.residents(in: house.id)
            precondition(inside.count + routine.residents(in: village.id).count == 1)
            if let person = inside.first, !entered {
                precondition(person.cell == JadeCell(0,6))
                entered = true
            }
        }
        precondition(entered && routine.residents(in: house.id)[0].point == counter.centre)
        routine.change(to: .night, in: world)
        tick(6)
        precondition(routine.residents(in: house.id).first?.frame != -1)
        tick(600)
        precondition(routine.residents(in: house.id).isEmpty && routine.residents(in: village.id).isEmpty)
        routine.change(to: .morning, in: world)
        tick(1080)
        precondition(routine.residents(in: village.id).first?.point == home.centre && authored == world)
        world.maps[0].gates = []
        routine.change(to: .golden, in: world)
        tick(120)
        precondition(routine.residents(in: village.id).first?.point == home.centre)

        // The two sides of a single doorway are also each other's landing
        // tiles. Opposite commutes should not leave both walkers waiting.
        let door = JadeGate(cell: JadeCell(13,3), destination: house.id,
                            arrival: JadeCell(0,6), matchTiles: true, returnID: UUID())
        world.maps[0].gates = [door]
        world.maps[1].gates = [door.reverse(from: village.id)!]
        var outgoing = npc, incoming = JadeCharacter(name: "小雨")
        let outside = JadeCell(11,3), inside = JadeCell(2,6)
        outgoing.setShift(.morning, map: village, cell: outside)
        outgoing.setShift(.midday, map: house, cell: inside)
        incoming.setShift(.morning, map: house, cell: inside)
        incoming.setShift(.midday, map: village, cell: outside)
        world.characters = [outgoing, incoming]
        routine = JadeRoutine(world, at: .morning)
        routine.change(to: .midday, in: world)
        tick(600)
        precondition(routine.residents(in: village.id).first?.id == incoming.id &&
                     routine.residents(in: village.id).first?.point == outside.centre)
        precondition(routine.residents(in: house.id).first?.id == outgoing.id &&
                     routine.residents(in: house.id).first?.point == inside.centre)
        print("Shift picker, road preference, blocked tiles, live conversation, matched gates, off duty and unreachable routes OK.")
    }

    static func checkAnji(_ project: JadeWorld, _ art: JadeArt, _ bundle: Bundle) throws {
        let studio = Studio(art: art, world: project)
        try studio.addAnji(bundle: bundle)
        let updated = studio.world
        try studio.addAnji(bundle: bundle)
        precondition(updated == studio.world && updated.maps == project.maps)
        try updated.checkCharacters(placements: true)
        let published = try updated.publication(art: art)
        let cast = Array(published.characters.dropFirst(project.characters.count))
        precondition(cast.count == 5 && Set(cast.map(\.appearance)).count == 5)
        precondition(Set(cast.compactMap { JadePlayPanel(npc: $0).speechLine?.voice }).count == 5)
        var custom = cast[0]
        custom.voiceID = "custom"
        let panel = JadePlayPanel(npc: custom)
        precondition(panel.speechLine?.voice == "custom" && panel.speechLine?.text == panel.greeting.text)
        panel.topic = custom.dialogue[0].id
        precondition(panel.speechLine?.text == custom.dialogue[0].answer.speechPages.first?.text)
        panel.story = "mei"
        precondition(panel.hasMoreSpeech && panel.spokenLine.english.hasSuffix("income too."))
        panel.continueSpeech()
        precondition(panel.hasMoreSpeech && panel.speechLine?.text == "这些种子送给你。种植蔬菜要选土壤肥沃的地方。")
        precondition(panel.spokenLine.pinyin.hasPrefix("Zhèxiē") && panel.spokenLine.english.hasPrefix("These seeds"))
        panel.continueSpeech()
        precondition(!panel.hasMoreSpeech && panel.spokenLine.text.hasSuffix("小屋里！"))
        panel.story = "li"
        precondition(panel.speechPage == 0 && panel.hasMoreSpeech)
        for key in ["li", "mei", "gift", "zhou", "repair"] {
            let line = JadeQuestScript.line(key)
            let pages = line.speechPages
            precondition(pages.count > 1 && pages.map(\.text).joined() == line.text)
            precondition(pages.map(\.english).joined(separator: " ") == line.english)
            precondition(pages.map(\.pinyin).joined(separator: " ") == line.pinyin)
            precondition(pages.allSatisfy { $0.text.filter { "。！？".contains($0) }.count <= 2 })
        }
        let sample = JadeLine("他说：“真的吗？！”只要3.5元。走吧！")
        precondition(sample.speechPages.map(\.text) == ["他说：“真的吗？！”只要3.5元。", "走吧！"])
        panel.shopping = true
        precondition(panel.speechLine == nil && JadePlayPanel(npc: nil).speechLine == nil)
        custom.voiceID = "silent"
        precondition(JadePlayPanel(npc: custom).speechLine == nil)
        let compounds = ["手艺","地板","楼上","楼下","脚步声","收音机","眼力","窗框","二胡","屋檐",
                         "面生","相亲","末班车","板子","学徒","甲方","人工","花盆","肩膀","衣柜","椅面",
                         "茉莉花茶","龙井茶","菜市场","面包店","面包师","材料费","茶馆","耳熟","熟能生巧"]
        for npc in published.characters {
            for line in npc.greetings + npc.dialogue.flatMap({ [$0.question, $0.answer] }) {
                let tokens = JadeLexicon.segments(line.text)
                let parts = tokens.map(\.text)
                precondition(parts.joined() == line.text)
                for part in tokens where part.english == nil {
                    precondition(part.text.range(of: #"[一-鿿]"#, options: .regularExpression) == nil,
                                 "Missing gloss: \(part.text) in \(line.text)")
                }
                for word in compounds where line.text.contains(word) {
                    precondition(parts.contains(word), "Split \(word) in \(line.text): \(parts)")
                }
            }
        }
        var memory = JadeEncounters()
        for npc in cast {
            let expected = npc.name == "周建国" ? 20 : 18
            precondition(npc.greetings.count == 10 && npc.dialogue.count == expected*3 && npc.schedule.count == 4)
            let lines = npc.greetings + npc.dialogue.flatMap { [$0.question, $0.answer] }
            precondition(lines.allSatisfy { !$0.english.isEmpty && !$0.pinyin.isEmpty })
            let first = memory.meet(npc, at: .morning)
            precondition(first.0.firstMeeting == true && first.1.filter { $0.homeJob == nil }.map(\.kind) == [.introduction, .work])
            var topics = Set(first.1.map(\.id)), greetings = Set([first.0.id])
            for phase in JadeTime.allCases {
                for i in 0..<8 {
                    let turn = memory.meet(npc, at: phase)
                    if i == 0 { precondition(turn.0.period == phase) }
                    precondition(!turn.1.contains { $0.kind == .introduction })
                    topics.formUnion(turn.1.map(\.id))
                    greetings.insert(turn.0.id)
                }
            }
            precondition(topics.count == expected && greetings.count == 10)
            for root in topics {
                let follow = npc.dialogue.filter { $0.parentID == root }
                precondition(follow.count == 2 && follow[0].answer.text != follow[1].answer.text)
            }
        }
        studio.undo()
        precondition(studio.world == project)
        let merchant = cast[0], carpenter = cast[3], manager = cast[4]
        var bag = JadeBag()
        for (npc,item) in [(merchant,JadeItem.tea),(merchant,.soap),(carpenter,.stool),(carpenter,.lantern)] {
            try bag.trade(npc.offers.first { $0.item == item }!, at: npc, buying: true)
            precondition(bag.count(item) == 1)
        }
        try bag.trade(merchant.offers.first { $0.item == .cabbage }!, at: merchant, buying: false)
        try bag.rent(.street, from: manager)
        precondition(bag.rental == .street && bag.coins == 33)
        precondition((try? bag.rent(.street, from: manager)) == nil)
        precondition((try? bag.commission(.expand)) == nil)
        for job in [JadeHomeJob.repair, .expand] {
            precondition(bag.nextJob == job)
            let root = carpenter.dialogue.first { $0.homeJob == job && $0.parentID == nil }!
            precondition(carpenter.dialogue.filter { $0.parentID == root.id && $0.homeJob == job }.count == 1)
            try bag.commission(job)
            precondition((try? bag.commission(job)) == nil)
        }
        precondition(bag.coins == 1 && bag.nextJob == nil)
        for home in JadeRental.allCases {
            let start = published.maps[0]
            let room = home.room(art: art, returningTo: JadeWalker(in: start))
            precondition(room.standable(room.spawn.centre))
            let extra = home.room(art: art, returningTo: JadeWalker(in: start), completed: .expand)
            precondition(room[JadeCell(3,6)].surface.hasSuffix("_worn") && extra[JadeCell(3,6)].surface == room.base)
            precondition(extra.columns == room.columns+5 && extra.standable(JadeCell(room.columns-1,6).centre))
            precondition(room.tiles.allSatisfy { art.entries[$0.surface] != nil })
            var world = published
            world.maps.append(room)
            var player = JadeWalker(in: room)
            for _ in 0..<100 where player.mapID == room.id {
                player.step(in: world, direction: CGPoint(x: 0,y: 1), seconds: 1/60)
            }
            precondition(player.mapID == start.id && player.point == start.spawn.centre)
        }
        let connected = try StarterWorld.anji(art, bundle: bundle).publication(art: art)
        precondition(connected.maps.count == 6 && connected.characters.count == 5)
        try checkWalkArt(connected.characters, bundle.bundleURL.deletingLastPathComponent())
        let lane = connected.maps.first { $0.properties["anji"] == "lane" }!
        precondition(lane.gates.count == 4 && connected.residents(in: lane, time: .morning).first?.character.name == "陈伯")
        // Run the full village offscreen too, including the route from the
        // tea house across the river and through the lane to Xiaoyu's rental.
        var routine = JadeRoutine(connected, at: .midday)
        let observer = JadeWalker(in: JadeMap("Offstage", columns: 8, rows: 8))
        for time in [JadeTime.golden, .night, .morning] {
            routine.change(to: time, in: connected)
            for _ in 0..<2000 { routine.advance(in: connected, seconds: 0.05, player: observer) }
            for npc in connected.characters {
                let shift = npc.shift(time)!
                let actual = routine.residents(in: shift.mapID).first { $0.id == npc.id }
                guard actual?.point == shift.cell.centre else {
                    let positions = connected.maps.flatMap { map in
                        routine.residents(in: map.id).map { "\($0.character.name) \(map.name) \($0.point)" }
                    }
                    throw JadeIssue("\(npc.name) couldn't reach \(shift.cell) at \(time.rawValue): \(positions)")
                }
            }
        }
        for gate in lane.gates where gate.cell.x > 0 {
            var visitor = JadeWalker(in: lane)
            visitor.point = JadeCell(gate.cell.x, gate.cell.y+1).centre
            for _ in 0..<30 where visitor.mapID == lane.id {
                visitor.step(in: connected, direction: CGPoint(x: 0,y: -1), seconds: 1/60)
            }
            precondition(visitor.mapID == gate.destination)
            for _ in 0..<90 where visitor.mapID != lane.id {
                visitor.step(in: connected, direction: CGPoint(x: 0,y: 1), seconds: 1/60)
            }
            precondition(visitor.mapID == lane.id)
        }
        print("Anji: 602 translated lines, 92 topics, connected shifts, trade, leases, repairs, expansion, tours and undo OK.")
    }

    static func checkWalkArt(_ cast: [JadeCharacter], _ output: URL) throws {
        let width = 4*5*32, height = 48*cast.count
        let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: JadeGround.bitmapInfo)!
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.scaleBy(x: 1, y: -1)
        ctx.interpolationQuality = .none
        for (row, npc) in cast.enumerated() {
            for (col, facing) in ["down", "right", "up", "left"].enumerated() {
                var poses = Set<Data>()
                for frame in -1...3 {
                    let image = npc.appearance.sprite(facing: facing, frame: frame)
                    precondition(image.width == 26 && image.height == 40)
                    poses.insert(image.dataProvider!.data! as Data)
                    let x = col*160 + (frame+1)*32, y = row*48
                    ctx.setFillColor(JadeRenderer.color(frame == -1 ? "e8d4b4" : "aba599"))
                    ctx.fill(CGRect(x: x,y: y,width: 32,height: 48))
                    ctx.jadeImage(image, in: CGRect(x: x+3,y: y+4,width: 26,height: 40))
                }
                precondition(poses.count >= 3)
            }
        }
        try NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
            .write(to: output.appending(path: "JadeVillagerWalk.png"))
    }

    static func checkTravel(_ world: JadeWorld) {
        let village = world.maps[0], tea = world.maps[1]
        var walker = JadeWalker(in: village)
        for _ in 0..<100 where walker.mapID == village.id {
            walker.step(in: world, direction: CGPoint(x: 0, y: -1), seconds: 1/60)
        }
        precondition(walker.mapID == tea.id && walker.point == tea.spawn.centre)
        for _ in 0..<100 where walker.mapID == tea.id {
            walker.step(in: world, direction: CGPoint(x: 0, y: 1), seconds: 1/60)
        }
        precondition(walker.mapID == village.id && walker.point == JadeCell(14, 10).centre)
        var hill = JadeMap("Hill", columns: 8, rows: 8)
        let low = JadeCell(2, 2), high = JadeCell(2, 3)
        hill[high].height = 1
        precondition(!hill.standable(high.centre, from: low.centre))
        hill[high].surface = "stairs"
        precondition(hill.standable(high.centre, from: low.centre))
        hill[high].height = 2
        precondition(!hill.standable(high.centre, from: low.centre))
        hill[high] = JadeTile(surface: "moss", height: 8)
        precondition(!hill.standable(JadeCell(2,4).centre))
        precondition(!hill.standable(JadeCell(2,5).centre))
        precondition(hill.standable(JadeCell(2,6).centre))
        hill[high].height = 1
        hill.spawn = JadeCell(2,4)
        for surface in ["grass", "stairs", "slope", "wood_stairs"] {
            hill[high].surface = surface
            let world = JadeWorld(name: "Hill", map: hill)
            var player = JadeWalker(in: hill)
            for _ in 0..<20 { player.step(in: world, direction: CGPoint(x: 0, y: -1), seconds: 1/60) }
            precondition(JadeCell(at: player.point) == (surface == "grass" ? hill.spawn : high))
        }
        print("Walked village → tea house → village. Elevation and stairs OK.")
    }

    static func checkRoads(_ art: JadeArt) throws {
        var a = JadeMap("A", columns: 10, rows: 9)
        var b = JadeMap("B", columns: 14, rows: 12)
        a.published = true
        b.published = true
        var project = JadeWorld(name: "Roads", map: a)
        project.maps.append(b)
        let studio = Studio(art: art, world: project)
        studio.connect(from: JadeCell(0,4), to: JadeCell(0,3))
        precondition(studio.gate?.arrival == JadeCell(13,3) && studio.gate?.matchesTiles == true)
        studio.editGate { $0.arrival = JadeCell(13,7) }
        let oneWay = studio.world
        studio.setTwoWay(true)
        let paired = studio.world
        let gate = studio.gate!
        precondition(gate.returnID != nil && paired.maps[1].gates.first == gate.reverse(from: a.id))
        studio.undo()
        precondition(studio.world == oneWay)
        studio.undo(redo: true)
        precondition(studio.world == paired)
        let published = try paired.publication(art: art)
        let world = try JSONDecoder().decode(JadeWorld.self, from: JSONEncoder().encode(published))
        try world.checkStructure(art: art)
        precondition(world == published && world.maps[1].spawn == b.spawn)

        func cross(_ world: JadeWorld, _ start: JadeCell, _ out: CGPoint, _ end: JadeCell) {
            var walker = JadeWalker(in: world.maps[0])
            walker.point = start.centre
            let back = CGPoint(x: -out.x, y: -out.y)
            let origin = JadeCell(start.x + Int(out.x), start.y + Int(out.y))
            for inwardSteps in [0, 24] {
                if inwardSteps != 0 {
                    for _ in 0..<24 { walker.step(in: world, direction: back, seconds: 1/60) }
                    precondition(walker.mapID == a.id)
                }
                for _ in 0..<50 where walker.mapID == a.id {
                    walker.step(in: world, direction: out, seconds: 1/60)
                }
                precondition(walker.mapID == b.id && walker.point == end.centre)
                for _ in 0..<inwardSteps { walker.step(in: world, direction: out, seconds: 1/60) }
                precondition(walker.mapID == b.id, "Bounced on arrival")
                for _ in 0..<50 where walker.mapID == b.id {
                    walker.step(in: world, direction: back, seconds: 1/60)
                }
                precondition(walker.mapID == a.id && walker.point == origin.centre)
            }
        }
        for lane in 0...1 {
            cross(world, JadeCell(1,3+lane), CGPoint(x: -1, y: 0), JadeCell(13,7+lane))
        }
        var traveler = JadeWalker(in: world.maps[0])
        traveler.point = JadeCell(1,4).centre
        var fade = JadeTravelFade.idle
        func fadeAcross(_ dx: CGFloat, to map: JadeMap, at landing: JadeCell) {
            let source = traveler.mapID
            func tick() {
                fade.update(&traveler, in: world, direction: CGPoint(x: dx, y: 0), seconds: 1/60, time: .midday)
            }
            for _ in 0..<30 where !fade.active { tick() }
            precondition(fade.active && fade.opacity == 0 && traveler.mapID == source)
            let departure = traveler.point
            var blackFrames = 0, previous = 0.0
            for _ in 0..<45 where fade.active {
                let leaving = traveler.mapID == source
                tick()
                precondition((0...1).contains(fade.opacity) && !traveler.walking)
                precondition(leaving ? fade.opacity >= previous : fade.opacity <= previous)
                if traveler.mapID == source {
                    precondition(traveler.point == departure)
                } else {
                    precondition(traveler.mapID == map.id && traveler.point == landing.centre)
                    if leaving { precondition(fade.opacity == 1) }
                }
                if fade.opacity == 1 { blackFrames += 1 }
                previous = fade.opacity
            }
            precondition(blackFrames >= 4 && !fade.active && fade.opacity == 0 && traveler.mapID == map.id)
        }
        fadeAcross(-1, to: b, at: JadeCell(13,8))
        fadeAcross(1, to: a, at: JadeCell(0,4))
        print("Round-trip travel fades, full-black camera swap, held input and matched lane OK.")
        studio.connect(from: JadeCell(4,0), to: JadeCell(5,0))
        precondition(studio.gate?.arrival == JadeCell(4,11))
        studio.setTwoWay(true)
        for lane in 0...1 {
            cross(studio.world, JadeCell(4+lane,1), CGPoint(x: 0, y: -1), JadeCell(4+lane,11))
        }
        let roads = studio.world
        studio.editGate { $0.arrival = JadeCell(12,7) }
        precondition(studio.error != nil && studio.world == roads, "Overwrote another return")
        studio.error = nil
        studio.selectGate(gate.id)
        studio.editGate { $0.arrival = JadeCell(13,11) }
        precondition(studio.gate?.arrival == JadeCell(13,10))
        precondition(studio.world.maps[1].gates.first { $0.id == gate.returnID }?.cell == JadeCell(13,10))
        try studio.world.checkStructure(art: art)
        studio.undo()
        precondition(studio.world == roads)
        studio.selectGate(gate.id)
        studio.splitGate()
        precondition(studio.map.gates.count == 3 && studio.world.maps[1].gates.count == 3)
        studio.editGate { $0.arrival = JadeCell(7,1) }
        precondition(studio.map.gates[1].arrival == JadeCell(13,8))
        _ = try studio.world.publication(art: art)
        studio.deleteSelection()
        precondition(studio.map.gates.count == 2 && studio.world.maps[1].gates.count == 2)
        studio.switchMap(b.id)
        studio.layer = .travel
        studio.use(.erase)
        let tile = JadeCell(13,8)
        studio.paint([tile], at: tile.centre, option: false)
        precondition(studio.map.gates.count == 1 && studio.world.maps[0].gates.count == 1)
        try studio.world.checkStructure(art: art)
        let copy = paired.maps[0].duplicate()
        precondition(copy.gates[0].returnID == nil && copy.gates[0].matchesTiles)
        let editor = Studio(art: art, world: paired)
        editor.switchMap(b.id)
        editor.selectGate(gate.returnID!)
        editor.editGate { $0.arrival = JadeCell(0,1) }
        precondition(editor.world.maps[0].gates[0].cell == JadeCell(0,1))
        editor.editGate { $0.aim(from: b, to: b) }
        precondition(editor.world.maps[0].gates.isEmpty && editor.map.gates.count == 2)
        try editor.world.checkStructure(art: art)
        let localCopy = editor.map.duplicate()
        try JadeWorld(name: "Local pair", map: localCopy).checkStructure(art: art)
        editor.setTwoWay(false)
        precondition(editor.map.gates.count == 1 && editor.gate?.returnID == nil)
        var invalid = paired
        invalid.maps[1][JadeCell(13,8)].blocked = true
        precondition((try? invalid.publication(art: art)) == nil)
        var stopped = JadeWalker(in: invalid.maps[0])
        stopped.point = JadeCell(1,4).centre
        for _ in 0..<30 { stopped.step(in: invalid, direction: CGPoint(x: -1, y: 0), seconds: 1/60) }
        precondition(stopped.mapID == a.id, "Blocked lane fell back to spawn or another lane")
        invalid = paired
        invalid.maps[1].gates.removeAll()
        precondition((try? invalid.checkStructure(art: art)) == nil)
        invalid = oneWay
        invalid.maps[0].gates[0].arrival = JadeCell(13,11)
        precondition((try? invalid.checkStructure(art: art)) == nil)
        invalid.maps[0].gates[0].matchTiles = nil
        try invalid.checkStructure(art: art)
        precondition(invalid.maps[0].gates[0].landing(from: JadeCell(0,4)) == JadeCell(13,11))
        print("Two-way roads on both axes, immediate and delayed return, split links, blocking, undo, legacy gates and publication OK.")
    }

    static func checkLandscape(_ art: JadeArt, _ output: URL) throws {
        var map = JadeMap("Willow bend", columns: 26, rows: 16)
        map.spawn = JadeCell(8, 9)
        for x in 0..<map.columns {
            let y = x < 8 ? x + 1 : x <= 13 ? 9 : 9 + (x - 13) / 3
            map[JadeCell(x, y)].surface = "path"
            if x > 8 { map[JadeCell(x, y+1)].surface = "path" }
        }
        for y in 0...8 {
            for x in 11...25 {
                let radius = hypot(Double(x-18) / 7.0, Double(y-4) / 3.8)
                if radius < 1 {
                    map[JadeCell(x,y)].surface = radius < 0.58 ? "deep_water" : "water"
                }
            }
        }
        for (id, x, y) in [("n_willow", 11, 5), ("n_lotus_bank", 21, 3), ("n_reeds", 13, 4),
                           ("n_pine", 2, 10), ("n_pine_cloud", 3, 12), ("n_pine_young", 5, 13),
                           ("n_cherry", 18, 14), ("s_lantern_post", 10, 8), ("s_lamp_stone", 22, 9)] {
            map.objects.append(JadeObject(art.builtins[id]!, at: JadeCell(x, y).base))
        }
        let model = Studio(art: art, world: JadeWorld(name: map.name, map: map))
        let cache = JadeRenderer.TerrainCache()
        func pixels(_ time: JadeTime) -> Data {
            bitmap(model.map, art: art, time: time, seconds: 0, cache: cache).dataProvider!.data! as Data
        }
        let natural = pixels(.midday)
        model.edit { $0.meadow.seed = 4503 }
        let shuffled = pixels(.midday)
        precondition(shuffled != natural && model.map.tiles == map.tiles && model.map.objects == map.objects)
        model.edit { $0.meadow.growth = .lush }
        precondition(pixels(.midday) != shuffled)
        let path = output.appending(path: "Meadow.jade.json")
        try model.world.write(path)
        let restored = try JadeWorld.read(path, art: art)
        precondition(restored.maps[0] == model.map)
        try render(model.map, art: art, time: .midday, at: output.appending(path: "JadeTrails.png"))
        model.undo()
        model.undo()
        precondition(pixels(.midday) == natural)
        let daylight = pixels(.morning), evening = pixels(.golden), dark = pixels(.night)
        precondition(Set([natural, daylight, evening, dark]).count == 4)
        model.edit { $0.objects = $0.objects.map { var o = $0; o.light = nil; return o } }
        precondition(pixels(.night) != dark && pixels(.midday) == natural)
        print("Meadow shuffle, density, undo, serialization, four light presets and night-only lamps OK.")
    }

    static func checkRelief(_ art: JadeArt, _ output: URL) throws {
        var map = JadeMap("云岭 · Cloud Ridge", columns: 36, rows: 24)
        map.spawn = JadeCell(16, 17)
        map.published = true
        map.wind = .breeze
        map.meadow = JadeMeadow(growth: .natural, seed: 507)
        for x in 0..<map.columns {
            let ridge = [11,11,12,12,12,12,11,10,10,10,11,11,11,11,11,11,11,11,
                         11,10,9,9,9,10,11,11,11,10,10,10,11,12,12,12,11,11][x]
            for y in 0..<map.rows {
                var tile = JadeTile(surface: "grass")
                if y <= ridge {
                    tile.height = x < 9 ? 3 : x < 21 ? 1 : x < 28 ? 2 : 4
                    if x < 9 { tile.surface = "moss" }
                    if x >= 21 && y >= ridge-2 { tile.surface = x < 28 ? "sand" : "stone" }
                    if y < 6 && x >= 10 && x < 18 { tile.height = 2; tile.surface = "bloom" }
                }
                if y > ridge && x < 12 && y < 18 - x/4 { tile.surface = y < 16 ? "water" : "deep_water" }
                if (x == 15 || x == 16) && y >= 7 { tile.surface = y == 11 ? "stairs" : "path" }
                if y == 5 && x == 14 { tile.surface = "slope" }
                if (18...19).contains(y) && x >= 16 { tile.surface = "path" }
                map[JadeCell(x,y)] = tile
            }
        }
        let giants = art.catalog.filter { $0.category == "Giant trees" }
        precondition(giants.filter { $0.id.hasPrefix("n_giant_bamboo") }.count == 2 && giants.count >= 9)
        for tree in giants {
            precondition(tree.frames.count == 4 && tree.height > 150 && tree.layer == .nature)
            precondition(tree.block.width > 0 && tree.block.width < CGFloat(tree.width) / 2)
            var grove = JadeMap("Tree", columns: 12, rows: 12)
            let root = JadeCell(6,10)
            grove.objects = [JadeObject(tree, at: root.base)]
            precondition(!grove.standable(root.centre) && grove.standable(JadeCell(6,8).centre))
        }
        for (id,x,y) in [("n_giant_pine",1,10), ("n_pine_young",4,10), ("n_giant_cloud",6,8),
                         ("n_giant_ginkgo",10,4), ("n_giant_cherry",16,4), ("n_shrub",11,10),
                         ("n_grass_tall",13,10), ("s_lamp_stone",17,10), ("n_boulder_moss",19,8),
                         ("n_giant_maple",24,7), ("n_grass_dry",24,9), ("n_boulder",30,9),
                         ("n_giant_camphor",32,8), ("n_fern",30,8), ("n_grass_tall",8,9),
                         ("n_pine_cloud",28,8), ("n_grass_gold",26,10), ("n_rock_split",34,9),
                         ("n_boulder_moss",32,9), ("n_lotus",4,15), ("n_lily_pads",7,15),
                         ("n_reeds",9,15), ("n_giant_willow",1,22), ("n_iris",6,18), ("n_rock_moss",12,15),
                         ("n_fern",18,14), ("n_bamboo",28,21), ("n_cherry",33,21),
                         ("n_shrub",6,21), ("n_fern",10,17), ("n_hydrangea",11,18), ("n_taihu",8,21),
                         ("n_bamboo_grove",18,22), ("n_rock_flat",13,19), ("n_boulder_river",10,15),
                         ("n_pine",34,17), ("n_rock_split",29,16), ("n_shrub",31,16),
                         ("s_lantern_post",20,17), ("n_lavender",22,16), ("n_azalea",24,16)] {
            map.objects.append(JadeObject(art.builtins[id]!, at: JadeCell(x,y).base))
        }
        let flowers = ["n_daisies", "n_grass", "n_fern_small", "n_meadow_pink", "n_grass_jade", "n_pebbles"]
        for i in 0..<110 {
            let placement = Int(JadeGround.hash(i, 742))
            let x = placement % map.columns, y = 7 + (placement >> 12) % 17
            let cell = JadeCell(x,y)
            guard map[cell].surface == "grass", x < 14 || x > 18,
                  JadeRelief.faceAbove(cell, in: map) == 0, JadeRelief.lipBelow(cell, in: map) == 0 else { continue }
            let entry = art.builtins[flowers[i % flowers.count]]!
            let point = CGPoint(x: cell.base.x + CGFloat(placement%13 - 6), y: cell.base.y - CGFloat(placement%16))
            map.objects.append(JadeObject(entry, at: point))
        }
        try render(map, art: art, time: .midday, at: output.appending(path: "JadeHeights.png"))
        let example = JadeWorld(name: map.name, map: map)
        try example.checkStructure(art: art)
        _ = try example.publication(art: art)
        try example.write(output.appending(path: "Cloud Ridge.jade.json"))
        let cache = JadeRenderer.TerrainCache()
        _ = bitmap(map, art: art, time: .midday, seconds: 0, cache: cache)
        for x in 9...15 { map[JadeCell(x,9)] = JadeTile(surface: "dirt", height: 8) }
        let edited = bitmap(map, art: art, time: .midday, seconds: 0, cache: cache)
        let fresh = bitmap(map, art: art, time: .midday, seconds: 0)
        precondition((edited.dataProvider!.data! as Data) == (fresh.dataProvider!.data! as Data))

        // Compare the same strip of rock below two different upper surfaces.
        var hill = JadeMap("Rock", columns: 5, rows: 7)
        func face(_ surface: String, _ height: Int) -> Data {
            for x in 0..<hill.columns { hill[JadeCell(x,1)] = JadeTile(surface: surface, height: height) }
            let image = bitmap(hill, art: art, time: .midday, seconds: 0, cache: cache)
            let strip = image.cropping(to: CGRect(x: 0, y: 48, width: 48, height: 60))!
            return NSBitmapImageRep(cgImage: strip).representation(using: .png, properties: [:])!
        }
        precondition(Set(["grass","sand","stone","soil"].map { face($0,3) }).count == 4)
        precondition(Set((0...8).map { face("grass",$0) }).count == 9)
        print("All nine elevations, upper-material selection and cached cliff edits OK.")
    }

    static func checkWind(_ art: JadeArt, _ output: URL) throws {
        var map = JadeMap("Sheltered garden", columns: 10, rows: 10)
        map.published = true
        map.spawn = JadeCell(2,8)
        let tree = art.builtins["n_camphor"]!
        let base = JadeCell(5,6).base
        map.objects.append(JadeObject(tree, at: base))
        let studio = Studio(art: art, world: JadeWorld(name: map.name, map: map))
        precondition(studio.map.wind == .light)
        studio.edit { $0.wind = .still }
        let quiet = studio.map
        studio.edit { $0.wind = .strong }
        let wind = studio.map
        studio.undo()
        precondition(studio.map == quiet && quiet.wind == .still && quiet.duplicate().wind == .still)
        let path = output.appending(path: "Wind.jade.json")
        try studio.world.publication(art: art).write(path)
        let saved = try JadeWorld.read(path, art: art)
        precondition(saved.maps[0] == quiet)
        let cache = JadeRenderer.TerrainCache()
        func pixels(_ map: JadeMap, _ seconds: Double) -> Data {
            bitmap(map, art: art, time: .midday, seconds: seconds, cache: cache).dataProvider!.data! as Data
        }
        precondition(pixels(quiet, 0) == pixels(quiet, 0.87))
        precondition(pixels(wind, 0) != pixels(wind, 0.87))
        var stream = quiet
        for x in 0..<10 { stream[JadeCell(x,1)].surface = "water" }
        precondition(pixels(stream, 0) != pixels(stream, 0.87))
        let flame = art.builtins["s_campfire"]!
        let spark = art.placedSprite(flame, at: base, seconds: 0, wind: .still)!
        precondition(spark.image !== art.placedSprite(flame, at: base, seconds: 0.25, wind: .still)!.image)
        let peaks = JadeWind.allCases.map { level in
            (0..<40).map { abs(art.placedSprite(tree, at: base, seconds: Double($0)*0.2, wind: level)!.bend) }.max()!
        }
        precondition(peaks[0] == 0 && peaks[1] == 0 && peaks[2] > 0 && peaks[3] > peaks[2])
        print("Wind defaults, still foliage, motion range, fire/water independence, undo and publication OK.")
    }

    static func checkCache(_ original: JadeMap, _ art: JadeArt) {
        var map = original
        let cache = JadeRenderer.TerrainCache()
        for frame in 0..<3 {
            if frame == 1 { map[JadeCell(11, 11)].surface = "water" }
            let time = Double(frame) / 3
            let direct = bitmap(map, art: art, time: .midday, seconds: time)
            let cached = bitmap(map, art: art, time: .midday, seconds: time, cache: cache)
            precondition((direct.dataProvider!.data! as Data) == (cached.dataProvider!.data! as Data))
        }
        print("Terrain cache matches direct rendering across a four-patch edit and water animation.")
    }

    static func checkContours(_ art: JadeArt) {
        // Sample every pixel along the intended centreline of a one-tile
        // stroke, not just the centres of the painted cells. Include joins
        // straddling the 12-tile cache boundary in both orientations.
        for vertical in [false, true] {
            func cell(_ a: Int, _ b: Int) -> JadeCell { vertical ? JadeCell(b, a) : JadeCell(a, b) }
            var map = JadeMap("Slope", columns: 18, rows: 18)
            for i in 0..<18 { map[cell(i, 8 + i/3)].surface = "path" }
            let side = 18 * jadeUnit
            let buffer = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8,
                                   bytesPerRow: side*4, space: CGColorSpaceCreateDeviceRGB(),
                                   bitmapInfo: JadeGround.bitmapInfo)!
            JadeGround.paint(map, art.ground, map.bounds, buffer)
            withExtendedLifetime(buffer) {
                let pixels = buffer.data!.assumingMemoryBound(to: UInt32.self)
                for along in (2*jadeUnit)..<(16*jadeUnit) {
                    let cross = 8*jadeUnit + along/3
                    let p = cell(along, cross)
                    let color = pixels[p.y*side+p.x]
                    precondition((color >> 16 & 255) > (color >> 8 & 255), "Gap in a shallow ochre path")
                }
            }
            let cache = JadeRenderer.TerrainCache()
            _ = bitmap(map, art: art, time: .midday, seconds: 0, cache: cache)
            map[cell(13,12)].surface = "grass"
            let cached = bitmap(map, art: art, time: .midday, seconds: 0, cache: cache)
            let fresh = bitmap(map, art: art, time: .midday, seconds: 0)
            precondition((cached.dataProvider!.data! as Data) == (fresh.dataProvider!.data! as Data))
        }
        print("Both shallow path axes are continuous and re-render correctly across patch boundaries.")
    }

    static func checkSprites(_ art: JadeArt) {
        func pixels(_ image: CGImage) -> [UInt32] {
            let w = image.width, h = image.height
            let cg = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4,
                               space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: JadeGround.bitmapInfo)!
            cg.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return withExtendedLifetime(cg) {
                Array(UnsafeBufferPointer(start: cg.data!.assumingMemoryBound(to: UInt32.self), count: w*h))
            }
        }
        func alpha(_ image: CGImage) -> [UInt8] { pixels(image).map { UInt8($0 >> 24) } }
        for id in ["hero_down", "hero_side", "hero_up"] {
            let asset = art.builtins[id]!
            precondition(asset.width == 26 && asset.height == 40 && asset.frames.count == 4)
            let frames = asset.frames.indices.map { pixels(art.image(id, frame: $0)!) }
            for frame in frames {
                let mask = frame.map { $0 >> 24 }
                precondition(Set(mask) == [0, 255] && mask.suffix(asset.width).contains(255))
            }
            // Near and far limbs can swap without changing the silhouette.
            precondition(frames[1] == frames[3] && Set(frames).count == 3)
        }
        let first = TerrainSwatches(art.ground), next = TerrainSwatches(art.ground)
        var masks = Set<[UInt8]>()
        for id in JadeGround.organic {
            let image = first[id]!, mask = alpha(image)
            precondition(mask == alpha(next[id]!) && masks.insert(mask).inserted)
            precondition(mask[image.width * (image.height / 2) + image.width / 2] == 255)
            precondition(mask.first == 0 && mask.last == 0 && !alpha(art.image(id)!).contains(0))
        }
        precondition(first["wood_bridge"] == nil && first["wood"] == nil)
        print("Native traveler poses and foot anchors, stable swatch silhouettes and fully opaque source tiles OK.")
    }

    static func checkPlot(_ village: JadeMap, _ art: JadeArt, _ output: URL) throws {
        var plot = JadeMap("Garden", columns: 16, rows: 16)
        let side = jadeUnit * 16
        let cache = JadeRenderer.TerrainCache()
        _ = bitmap(plot, art: art, time: .midday, seconds: 0, cache: cache)
        for y in 10...13 {
            for x in 9...13 { plot[JadeCell(x,y)].surface = "soil" }
        }
        let cg = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side*4,
                           space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: JadeGround.bitmapInfo)!
        JadeGround.paint(plot, art.ground, plot.bounds, cg)
        withExtendedLifetime(cg) {
            let pixels = cg.data!.assumingMemoryBound(to: UInt32.self)
            func earth(_ x: Int, _ y: Int) -> Bool {
                let texel = pixels[y*side+x]
                return (texel >> 16 & 255) > (texel >> 8 & 255)
            }
            let left = 9 * jadeUnit, top = 10 * jadeUnit, right = 14 * jadeUnit, bottom = 14 * jadeUnit
            precondition(!earth(left, top) && !earth(right-1, top))
            var margin = Set<Int>()
            for x in (left+12)..<(right-12) {
                margin.insert(((top-8)...(top+8)).first { earth(x, $0) }!)
                for y in (top+12)..<(bottom-12) { precondition(earth(x,y), "Gap inside joined field") }
            }
            precondition(margin.count >= 4, "Rigid field edge")
        }
        let cached = bitmap(plot, art: art, time: .midday, seconds: 0, cache: cache)
        let fresh = bitmap(plot, art: art, time: .midday, seconds: 0)
        precondition((cached.dataProvider!.data! as Data) == (fresh.dataProvider!.data! as Data))

        // Exercise all 16 arrangements, including single cells, inward
        // corners, and two plots meeting diagonally. Never cut out a crop.
        var corners = JadeMap("Corners", columns: 16, rows: 16)
        for mask in 0..<16 {
            for bit in 0..<4 where mask & (1 << bit) != 0 {
                let cell = JadeCell(mask % 4 * 4 + 1 + bit % 2, mask / 4 * 4 + 1 + bit / 2)
                corners[cell].surface = "soil"
            }
        }
        JadeGround.paint(corners, art.ground, corners.bounds, cg)
        withExtendedLifetime(cg) {
            let pixels = cg.data!.assumingMemoryBound(to: UInt32.self)
            for y in 0..<16 {
                for x in 0..<16 {
                    let cell = JadeCell(x,y)
                    let color = pixels[Int(cell.centre.y) * side + Int(cell.centre.x)]
                    let earth = (color >> 16 & 255) > (color >> 8 & 255)
                    precondition(earth == (corners[cell].surface == "soil"))
                }
            }
        }
        var sample = village
        sample.spawn = JadeCell(4, 13)
        let detail = CGContext(data: nil, width: 864, height: 624, bitsPerComponent: 8, bytesPerRow: 0,
                               space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: JadeGround.bitmapInfo)!
        detail.translateBy(x: 0, y: CGFloat(detail.height))
        detail.scaleBy(x: 3, y: -3)
        detail.translateBy(x: -24, y: -264)
        JadeRenderer.draw(sample, in: detail, art: art, seconds: 0, time: .midday, walker: JadeWalker(in: sample))
        let png = NSBitmapImageRep(cgImage: detail.makeImage()!).representation(using: .png, properties: [:])!
        try png.write(to: output.appending(path: "JadeHarvest.png"))
        print("Rounded planted corners, rough grass margin, continuous furrows and cached plot edits OK.")
    }

    static func bitmap(_ map: JadeMap, art: JadeArt, time: JadeTime, seconds: Double,
                       cache: JadeRenderer.TerrainCache? = nil, residents: [JadeResident] = []) -> CGImage {
        let w = Int(map.bounds.width), h = Int(map.bounds.height)
        let cg = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4,
                           space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        cg.translateBy(x: 0, y: CGFloat(h))
        cg.scaleBy(x: 1, y: -1)
        JadeRenderer.draw(map, in: cg, art: art, seconds: seconds, time: time, walker: JadeWalker(in: map),
                          cache: cache, residents: residents)
        return cg.makeImage()!
    }

    static func render(_ map: JadeMap, art: JadeArt, time: JadeTime, at url: URL, residents: [JadeResident] = []) throws {
        let image = bitmap(map, art: art, time: time, seconds: 0, residents: residents)
        let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
        try data.write(to: url)
    }
}
