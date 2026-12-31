import SwiftUI
import UniformTypeIdentifiers

extension Studio {
    func pickImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        pendingImage = url
        sheet = .importing
    }
}

enum RoomPlan: String, CaseIterable {
    case rectangle = "Rectangle", corner = "L-shaped", wings = "Side rooms", empty = "Empty canvas"

    func apply(to map: inout JadeMap) {
        map.interior = JadeInterior()
        let w = map.columns, h = map.rows
        let hall = h/2
        for y in 0..<h {
            for x in 0..<w {
                let cut: Bool
                switch self {
                case .empty: cut = true
                case .rectangle: cut = false
                case .corner: cut = x >= max(w/2+1, w*3/5) && y >= max(3, h*2/3)
                case .wings:
                    let wing = min(x, w-1-x)
                    if wing == w/4 {
                        // The connecting neck includes two wall rows and a two-tile opening.
                        cut = y < hall-2 || y > hall+1
                    } else {
                        cut = wing < w/4 && (y < h/6 || y >= h-h/6)
                    }
                }
                if cut { map[JadeCell(x,y)].surface = JadeInterior.outside }
            }
        }
    }
}

struct StudioDialog: View {
    let studio: Studio
    let kind: StudioSheet
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var cols = 32
    @State private var rows = 22
    @State private var base = "grass"
    @State private var interior = false
    @State private var floor = "wood"
    @State private var plan = RoomPlan.rectangle
    @State private var layer = JadeLayer.decor
    @State private var image: CGImage?
    @State private var data: Data?
    @State private var mode = 0
    @State private var width = 24
    @State private var height = 24
    @State private var fps = 6.0
    @State private var solid = false
    @State private var light = false
    @State private var issue: String?

    private var title: String {
        switch kind {
        case .newProject: "New project"
        case .newMap: "New map"
        case .collection: "New collection"
        case .prefab: "Save selection as prefab"
        case .importing: "Import artwork"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title).font(.title2.bold())
            TextField("Name", text: $name).textFieldStyle(.roundedBorder)
            if kind == .newProject || kind == .newMap {
                Picker("Environment", selection: $interior) {
                    Text("Outdoors").tag(false)
                    Text("Interior").tag(true)
                }.pickerStyle(.segmented)
                if interior {
                    Picker("Room plan", selection: $plan) {
                        ForEach(RoomPlan.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Picker("Floor", selection: $floor) {
                        ForEach(studio.available.filter { $0.category == "Floors" && $0.id != JadeInterior.outside }) {
                            Text($0.name).tag($0.id)
                        }
                    }
                    Text(plan == .empty
                         ? "Draw the floor or outline a room with walls and fill it. Place a spawn on the floor before playing."
                         : "Erase terrain to cut away the room. Paint floor to extend it. The outer walls follow the shape.")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Picker("Base terrain", selection: $base) {
                        ForEach(studio.available.filter { $0.layer == .terrain && $0.id != JadeInterior.outside }) { entry in
                            Text(entry.name).tag(entry.id)
                        }
                    }
                }
                HStack {
                    Stepper("Width  \(cols)", value: $cols, in: 4...160)
                    Spacer()
                    Stepper("Height  \(rows)", value: $rows, in: 4...160)
                }
                Text("\(cols * jadeUnit) × \(rows * jadeUnit) pixels   ·   \(jadeUnit) px tiles").foregroundStyle(.secondary)
            }
            if kind == .importing { importFields }
            if let issue { Text(issue).foregroundStyle(.orange) }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button(kind == .importing ? "Import" : "Create") { accept() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24).frame(width: 400)
        .onAppear {
            guard kind == .importing, let file = studio.pendingImage else { return }
            name = file.deletingPathExtension().lastPathComponent
            do {
                let png = try Data(contentsOf: file)
                guard let decoded = JadeArt.decode(png) else { throw JadeIssue("Invalid PNG.") }
                data = png
                image = decoded
            } catch { issue = error.localizedDescription }
        }
    }

    @ViewBuilder private var importFields: some View {
        if let image {
            Image(decorative: image, scale: 1).resizable().interpolation(.none).scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: 120).background(Color.ink)
            Text("\(image.width) × \(image.height) · left to right, top to bottom").font(.caption)
        }
        Picker("Import as", selection: $mode) {
            Text("Sprite").tag(0)
            Text("Tileset").tag(1)
            Text("Animation").tag(2)
        }.pickerStyle(.segmented).labelsHidden()
        if mode != 0 {
            HStack {
                TextField("Frame width", value: $width, format: .number)
                Text("×")
                TextField("Frame height", value: $height, format: .number)
                Text("px")
            }
        }
        if mode == 2 { Stepper("Frames/sec  \(Int(fps))", value: $fps, in: 1...30) }
        Picker("Layer", selection: $layer) {
            ForEach(JadeLayer.allCases.filter { $0 == .terrain || $0.canPlace }, id: \.self) {
                Text($0.rawValue.capitalized).tag($0)
            }
        }
        if layer.canPlace {
            Toggle("Default solid base", isOn: $solid)
            Toggle("Default night light", isOn: $light)
        } else { Text("Terrain frames will fill a 24 × 24 tile.").font(.caption) }
    }

    private func accept() {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        switch kind {
        case .newMap, .newProject:
            if interior && plan == .wings && (cols < 12 || rows < 8) {
                issue = "Side rooms need a map at least 12 × 8."
                return
            }
            var map = JadeMap(name, columns: cols, rows: rows, base: interior ? floor : base)
            if interior { plan.apply(to: &map) }
            if kind == .newProject {
                guard studio.flush() else { issue = studio.error; return }
                var world = JadeWorld(name: name, map: map)
                world.imports = studio.world.imports.filter { $0.id == map.base }
                studio.replace(world)
            } else { studio.add(map) }
            if interior {
                studio.libraryTab = 0
                studio.query = ""
                studio.category = "Floors"
                studio.choose(floor)
            } else { studio.libraryTab = 1 }
        case .collection:
            guard !["All", "Favorites", "Prefabs", "Imported"].contains(name),
                  studio.world.collections[name] == nil, !studio.available.contains(where: { $0.category == name })
            else { issue = "Choose a unique name."; return }
            studio.change { $0.collections[name] = [] }
        case .prefab: studio.createPrefab(name)
        case .importing:
            guard let data, let image else { return }
            do {
                try studio.addSprites(sheet: data, name: name, width: mode == 0 ? image.width : width,
                                      height: mode == 0 ? image.height : height, animation: mode == 2, fps: fps,
                                      destination: layer, blocking: solid, lit: light)
            } catch { issue = error.localizedDescription; return }
        }
        dismiss()
    }
}
