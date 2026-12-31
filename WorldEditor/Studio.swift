import AppKit
import CryptoKit
import Observation
import SwiftUI

enum StudioTool: String, CaseIterable {
    case select, hand, brush, rectangle, fill, erase, sample, height, collision, spawn, gate

    var label: String {
        switch self {
        case .select: "Select / move"
        case .hand: "Pan"
        case .brush: "Paint / place"
        case .rectangle: "Rectangle fill"
        case .fill: "Flood fill"
        case .erase: "Erase"
        case .sample: "Eyedropper"
        case .height: "Elevation"
        case .collision: "Walkability"
        case .spawn: "Player spawn"
        case .gate: "Travel zone"
        }
    }
    var icon: String {
        switch self {
        case .select: "cursorarrow"
        case .hand: "hand.raised"
        case .brush: "paintbrush.pointed"
        case .rectangle: "rectangle.dashed"
        case .fill: "drop.fill"
        case .erase: "eraser"
        case .sample: "eyedropper"
        case .height: "mountain.2"
        case .collision: "shield.lefthalf.filled"
        case .spawn: "figure.walk"
        case .gate: "door.left.hand.open"
        }
    }
    var key: String {
        switch self {
        case .select: "v"
        case .hand: "h"
        case .brush: "b"
        case .rectangle: "r"
        case .fill: "g"
        case .erase: "e"
        case .sample: "i"
        case .height: "u"
        case .collision: "c"
        case .spawn: "s"
        case .gate: "t"
        }
    }
}

enum StudioViewport: String, CaseIterable {
    case desktop = "Desktop", portrait = "Portrait", landscape = "Landscape"
    var size: CGSize? {
        switch self {
        case .desktop: nil
        case .portrait: CGSize(width: 393, height: 852)
        case .landscape: CGSize(width: 852, height: 393)
        }
    }
    var safeInsets: EdgeInsets {
        switch self {
        case .desktop: EdgeInsets()
        case .portrait: EdgeInsets(top: 59, leading: 0, bottom: 34, trailing: 0)
        case .landscape: EdgeInsets(top: 0, leading: 59, bottom: 21, trailing: 59)
        }
    }
    var icon: String {
        switch self {
        case .desktop: "desktopcomputer"
        case .portrait: "iphone"
        case .landscape: "iphone.landscape"
        }
    }
}

enum StudioSheet: String, Identifiable {
    case newMap, newProject, prefab, collection, importing
    var id: String { rawValue }
}

enum ElevationBrush: String, CaseIterable {
    case raise = "Raise", lower = "Lower", set = "Set level"

    func height(from original: Int, level: Int, reversed: Bool) -> Int {
        if self == .set { return reversed ? 0 : level }
        let change = (self == .raise) != reversed ? 1 : -1
        return min(8, max(0, original + change))
    }
}

enum Passage: String, CaseIterable {
    case block = "Block", allow = "Open", inherit = "Reset"
    var flag: Bool? {
        switch self {
        case .block: true
        case .allow: false
        case .inherit: nil
        }
    }
}

@MainActor @Observable
final class Studio {
    let art: JadeArt
    @ObservationIgnored lazy var swatches = TerrainSwatches(art.ground)
    private(set) var world: JadeWorld
    private(set) var active: UUID
    private let defaults: UserDefaults
    private var mapInbox: [JadeMap] = []
    var url: URL?
    var dirty = false
    var status = "Ready"
    var error: String?
    var sheet: StudioSheet?
    var characterDraft: JadeCharacter?
    var selectedCharacter: UUID?
    var placingCharacter: UUID?
    var placementScope = ShiftScope.always
    var pendingImage: URL?
    var tool = StudioTool.select
    var stamp = "grass"
    var prefabID: UUID?
    var selection: Set<UUID> = []
    var selectedGate: UUID?
    var inspectedCell: JadeCell?
    var libraryTab = 0
    var category = "All"
    var query = ""
    var brush = 1
    var elevation = 1
    var elevationBrush = ElevationBrush.raise
    var showHeights = false
    var passage = Passage.block
    var layer = JadeLayer.terrain
    var hidden: Set<JadeLayer> = []
    var locked: Set<JadeLayer> = []
    var showGrid = true
    var snap = true
    var showCollision = false
    var showTravel = true
    var zoom = 1.0
    var pan = CGPoint.zero
    var fitRequest = 0
    private(set) var playSession: JadePlaySession?
    var playing: Bool { playSession != nil }
    var viewport = StudioViewport.desktop
    var previewClock: JadeClock? { playSession?.clock }
    private let progressDirectory: URL
    var history: [Snapshot] = []
    var future: [Snapshot] = []
    @ObservationIgnored private var before: Snapshot?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored weak var surface: StudioCanvas?

    struct Snapshot {
        let world: JadeWorld
        let active: UUID
    }

    init(art: JadeArt, world: JadeWorld, defaults: UserDefaults = .standard, progressDirectory: URL? = nil) {
        self.art = art
        self.world = world
        self.active = world.start
        self.defaults = defaults
        self.progressDirectory = progressDirectory ?? Self.support.appending(path: "Playtests", directoryHint: .isDirectory)
        art.install(world.imports)
    }

    var index: Int { world.maps.firstIndex { $0.id == active } ?? 0 }
    var map: JadeMap { world.maps[index] }
    // Overlapping brush stamps in a drag must raise a tile only once.
    var strokeOrigin: JadeMap { before?.world.map(active) ?? map }
    var asset: JadeAsset? { art.entries[stamp] }
    var prefab: JadePrefab? { world.prefabs.first { $0.id == prefabID } }
    var gate: JadeGate? { map.gates.first { $0.id == selectedGate } }
    var selectedObjects: [JadeObject] { map.objects.filter { selection.contains($0.id) } }
    var collisionVisible: Bool { (showCollision || tool == .collision) && !hidden.contains(.collisions) }
    var gatesVisible: Bool { (showTravel || tool == .gate || tool == .spawn) && !hidden.contains(.travel) }
    var drawingTime: JadeTime { previewClock?.period ?? map.time }
    var available: [JadeAsset] {
        (art.catalog + world.imports).filter { $0.category != "_internal" && $0.libraryID == $0.id }
    }

    // Each stroke/drag has one copy-on-write snapshot, irrespective of its
    // number of mouse events. Inspector edits use the same transaction API.
    func begin() {
        guard before == nil else { return }
        before = Snapshot(world: world, active: active)
    }

    func finish() {
        guard let old = before else { return }
        before = nil
        guard old.world != world else { return }
        history.append(old)
        if history.count > 80 { history.removeFirst() }
        future.removeAll()
        changed()
    }

    func change(_ body: (inout JadeWorld) -> Void) {
        guard !playing else { return }
        let atomic = before == nil
        if atomic { begin() }
        body(&world)
        if atomic { finish() }
    }

    func edit(_ body: (inout JadeMap) -> Void) {
        let i = index
        change { body(&$0.maps[i]) }
    }

    func editSelection(_ body: (inout JadeObject) -> Void) {
        let ids = selection, protected = locked
        edit { map in
            for i in map.objects.indices where ids.contains(map.objects[i].id) && !protected.contains(map.objects[i].layer) {
                let original = map.objects[i].point
                body(&map.objects[i])
                let item = map.objects[i]
                if item.point != original, let asset = art.entries[item.asset], !map.acceptsAnchor(item.point, for: asset) {
                    map.objects[i].point = original
                }
            }
        }
    }

    func undo(redo: Bool = false) {
        guard !playing else { return }
        finish()
        guard let snapshot = redo ? future.popLast() : history.popLast() else { return }
        let previous = Snapshot(world: world, active: active)
        if redo { history.append(previous) } else { future.append(previous) }
        world = snapshot.world
        switchMap(snapshot.active)
        if prefab == nil { prefabID = nil }
        changed()
        if asset == nil { stamp = "grass"; layer = .terrain }
        if !["All", "Favorites", "Prefabs"].contains(category), world.collections[category] == nil,
           !available.contains(where: { $0.category == category }) { category = "All" }
    }

    private func changed() {
        art.install(world.imports)
        dirty = true
        status = "Unsaved changes"
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.25, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.dirty else { return }
                if self.before != nil { self.changed(); return }
                self.save(automatic: true)
            }
        }
    }

    func clearSelection() {
        selection = []
        selectedCharacter = nil
        placingCharacter = nil
        selectedGate = nil
        inspectedCell = nil
    }

    func switchMap(_ id: UUID) {
        guard world.map(id) != nil else { return }
        if active != id { fitRequest += 1 }
        active = id
        clearSelection()
        surface?.focus()
    }

    func add(_ map: JadeMap) {
        change { $0.maps.append(map) }
        switchMap(map.id)
    }

    func removeMap(_ id: UUID) {
        guard world.maps.count > 1 else { return }
        guard !world.maps.contains(where: { $0.id != id && $0.gates.contains { $0.destination == id } }) else {
            error = "Remove the connections leading to this map first."
            return
        }
        change { world in
            world.maps.removeAll { $0.id == id }
            if !world.characters.isEmpty {
                var cast = world.characters
                for i in cast.indices { cast[i].schedule.removeAll { $0.mapID == id } }
                world.characters = cast
            }
            if world.start == id { world.start = world.maps[0].id }
        }
        if id == active { switchMap(world.start) }
    }

    func choose(_ id: String) {
        guard let item = art.entries[id] else { return }
        stamp = id
        prefabID = nil
        layer = item.layer
        tool = .brush
        clearSelection()
        surface?.focus()
    }

    func use(_ next: StudioTool) {
        placingCharacter = nil
        tool = next
        if next != .select { clearSelection() }
        switch next {
        case .height, .fill, .rectangle:
            if next == .rectangle && drawingRoomWalls {
                layer = .buildings
                break
            }
            if asset?.layer != .terrain { stamp = map.interior == nil ? "grass" : map.base }
            layer = .terrain
            prefabID = nil
        case .collision: layer = .collisions
        case .gate, .spawn: layer = .travel
        case .brush: layer = asset?.layer ?? .terrain
        default: break
        }
        surface?.focus()
    }

    func deleteSelection() {
        if let id = selectedCharacter {
            unplaceCharacter(id)
        } else if let gate {
            removeGate(gate)
        } else if let inspectedCell, map.interior != nil, selection.isEmpty {
            eraseRoomCell(inspectedCell)
        } else {
            let ids = selection, protected = locked
            edit { $0.objects.removeAll { ids.contains($0.id) && !protected.contains($0.layer) } }
        }
        clearSelection()
    }

    func togglePlay(fromSelectedMap: Bool = false) {
        if playing {
            guard saveProgress() else { return }
            playSession = nil
            status = "Playtest saved"
            surface?.focus()
            return
        }
        finish()
        do {
            try world.checkCharacters(placements: true)
            // The initial sample is generated with new IDs on every launch.
            // Give it a normal project file before creating its first checkpoint.
            if url == nil || dirty { save(automatic: true) }
            guard !dirty else { return }
            guard let url else { return }
            let saved = try JadeCheckpoint.read(progressURL(for: url))
            let run = JadePlaySession(world: world, start: map, save: saved)
            run.connectCottage(art: art)
            if fromSelectedMap {
                run.tour = nil
                run.player = JadeWalker(in: map)
            }
            guard (run.tour ?? run.project).map(run.player.mapID)?.standable(run.player.point) == true else {
                throw JadeIssue("The spawn is blocked. Use the spawn tool (S) to move it to a walkable tile.")
            }
            playSession = run
        } catch { self.error = error.localizedDescription }
    }

    private func progressURL(for document: URL) -> URL {
        let path = document.standardizedFileURL.path
        let key = SHA256.hash(data: Data(path.utf8)).map { String(format: "%02x", $0) }.joined()
        return progressDirectory.appending(path: key + ".json")
    }

    @discardableResult
    func saveProgress() -> Bool {
        guard let playSession, let url else { return true }
        do {
            try playSession.checkpoint().write(progressURL(for: url))
            return true
        } catch {
            self.error = "Couldn’t save playtest progress: \(error.localizedDescription)"
            return false
        }
    }

    // MARK: Documents

    private static let recentKey = "JadeStudio.lastProject"
    private static let importedKey = "JadeStudio.importedMapIDs"
    static var support: URL {
        URL.applicationSupportDirectory.appending(path: "Jade Studio", directoryHint: .isDirectory)
    }

    func resume(bundle: Bundle = .main) {
        if let path = defaults.string(forKey: Self.recentKey),
           FileManager.default.fileExists(atPath: path) {
            load(URL(fileURLWithPath: path))
        } else {
            prepareQuestMaps()
        }
        // Prepared maps are separate from the open project until the user
        // imports them. Stable IDs keep later builds from re-queuing them.
        do {
            var seen = Set(defaults.stringArray(forKey: Self.importedKey) ?? [])
            let files = bundle.urls(forResourcesWithExtension: "json", subdirectory: "PendingMaps") ?? []
            var inbox: [JadeMap] = []
            for file in files.sorted(by: { $0.path < $1.path }) {
                let pack = try JadeWorld.read(file, art: art)
                guard pack.imports.isEmpty, pack.maps.allSatisfy({ $0.gates.isEmpty }) else {
                    throw JadeIssue("\(pack.name) needs linked maps or custom art. Open it as a separate project.")
                }
                for var map in pack.maps where seen.insert(map.id.uuidString).inserted {
                    map.published = false
                    inbox.append(map)
                }
            }
            mapInbox = inbox
        } catch { self.error = "Couldn’t load prepared maps: \(error.localizedDescription)" }
    }

    var pendingMaps: [JadeMap] {
        mapInbox.filter { world.map($0.id) == nil }
    }

    private func prepareQuestMaps() {
        guard world.questLocations == nil else { return }
        do {
            let previous = try url.flatMap { try JadeCheckpoint.read(progressURL(for: $0)) }
            guard previous?.home != nil || world.characters.contains(where: { JadeQuest.people.contains($0.questName) }) else { return }
            var next = world
            guard next.installCottage(art: art, legacy: previous) else { return }
            try next.checkStructure(art: art)
            world = next
            changed()
            status = "Added Old cottage and Cottage yard · Settling In"
        } catch {
            self.error = "Couldn’t prepare the quest maps: \(error.localizedDescription)"
        }
    }

    func importPendingMaps() {
        let additions = pendingMaps
        guard let first = additions.first, !playing else { return }
        finish()
        do {
            var merged = world
            merged.maps += additions
            try merged.checkStructure(art: art)
            // Write the current live edits and the maps together. If the
            // write fails, neither the document nor the inbox is consumed.
            let target = try writeProject(merged, to: url)
            change { $0 = merged }
            switchMap(first.id)
            libraryTab = 1
            didSave(target, status: "Imported and saved \(additions.count) maps")
            let prior = defaults.stringArray(forKey: Self.importedKey) ?? []
            defaults.set(prior + mapInbox.map { $0.id.uuidString }, forKey: Self.importedKey)
            mapInbox.removeAll()
        } catch { self.error = "Couldn’t import maps: \(error.localizedDescription)" }
    }

    func replace(_ next: JadeWorld, from path: URL? = nil) {
        guard saveProgress() else { return }
        playSession = nil
        characterDraft = nil
        timer?.invalidate()
        before = nil
        history = []
        future = []
        world = next
        art.install(next.imports)
        active = next.start
        placementScope = .always
        url = path
        hidden = []
        locked = []
        clearSelection()
        category = "All"
        query = ""
        stamp = "grass"
        prefabID = nil
        tool = .select
        layer = .terrain
        fitRequest += 1
        dirty = path == nil
        status = path == nil ? "New project" : "Opened \(path!.lastPathComponent)"
        if let path { defaults.set(path.path, forKey: Self.recentKey) }
        else { changed() }
        prepareQuestMaps()
    }

    func load(_ path: URL) {
        do {
            var next = try JadeWorld.read(path, art: art)
            for i in next.maps.indices {
                next.maps[i].upgradeLegacyRoom(using: art)
            }
            // Never autosave edits over a publication.
            let isExport = next.isPublication == true || path.lastPathComponent == "JadeWorld.json"
            next.isPublication = nil
            replace(next, from: isExport ? nil : path)
        } catch { self.error = error.localizedDescription }
    }

    func open() {
        guard flush() else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        if panel.runModal() == .OK, let url = panel.url { load(url) }
    }

    @discardableResult
    func flush() -> Bool {
        finish()
        if dirty { save(automatic: true) }
        return !dirty && saveProgress()
    }

    func save(automatic: Bool = false, as copy: Bool = false) {
        do {
            var destination = url
            if !automatic && (copy || destination == nil || destination?.deletingLastPathComponent().standardizedFileURL == Self.support.standardizedFileURL) {
                let panel = NSSavePanel()
                panel.allowedContentTypes = [.json]
                panel.nameFieldStringValue = "\(world.name).jade.json"
                guard panel.runModal() == .OK, let selected = panel.url else { return }
                destination = selected
            }
            let target = try writeProject(world, to: destination)
            didSave(target, status: automatic ? "Autosaved" : "Saved")
        } catch {
            self.error = "Couldn’t save: \(error.localizedDescription)"
        }
    }

    private func writeProject(_ project: JadeWorld, to destination: URL?) throws -> URL {
        let target: URL
        if let destination { target = destination }
        else {
            try FileManager.default.createDirectory(at: Self.support, withIntermediateDirectories: true)
            target = Self.support.appending(path: "\(UUID().uuidString).jade.json")
        }
        guard target.lastPathComponent != "JadeWorld.json" else {
            throw JadeIssue("JadeWorld.json is reserved for the game. Use a different project filename.")
        }
        try project.write(target)
        return target
    }

    private func didSave(_ target: URL, status: String) {
        let previous = url
        timer?.invalidate()
        dirty = false
        url = target
        self.status = status
        defaults.set(target.path, forKey: Self.recentKey)
        // Save As starts an independent copy at the same point in the story.
        if let previous, previous.standardizedFileURL != target.standardizedFileURL {
            do {
                let save = try playSession?.checkpoint() ?? JadeCheckpoint.read(progressURL(for: previous))
                try save?.write(progressURL(for: target))
            } catch { self.error = "Project saved, but couldn’t copy playtest progress: \(error.localizedDescription)" }
        }
    }

    func publish() {
        guard flush() else { return }
        do {
            let release = try world.publication(art: art)
            let panel = NSSavePanel()
            panel.title = "Publish ready maps"
            panel.message = "Use JadeWorld.json in LearnChinese/Game/Maps to bundle it. Or send the JSON to Files on your phone."
            panel.prompt = "Publish"
            panel.allowedContentTypes = [.json]
            panel.nameFieldStringValue = "JadeWorld.json"
            let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            panel.directoryURL = repo.appending(path: "LearnChinese/Game/Maps")
            guard panel.runModal() == .OK, let output = panel.url else { return }
            guard output.standardizedFileURL != url?.standardizedFileURL,
                  !output.lastPathComponent.hasPrefix("vg_map_"), !output.lastPathComponent.hasSuffix(".jade.json")
            else { throw JadeIssue("Choose a separate publication file, not a project or story map.") }
            try release.write(output)
            status = "Published \(release.maps.count) maps"
        } catch { self.error = error.localizedDescription }
    }
}
