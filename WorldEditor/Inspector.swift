import SwiftUI

struct Inspector: View {
    @Bindable var studio: Studio

    private func mapField<T>(_ path: WritableKeyPath<JadeMap, T>) -> Binding<T> {
        Binding(get: { studio.map[keyPath: path] }, set: { value in studio.edit { $0[keyPath: path] = value } })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 13) {
                if let character = studio.placing ?? studio.resident?.character {
                    CharacterInspector(studio: studio, npc: character)
                } else if let gate = studio.gate {
                    GateEditor(studio: studio, gate: gate)
                } else if let object = studio.selectedObjects.first {
                    ObjectEditor(studio: studio, object: object)
                } else if let cell = studio.inspectedCell, studio.map.contains(cell) {
                    tile(cell)
                } else if studio.tool != .select && studio.tool != .hand {
                    tool
                }
                Divider()
                mapSettings
            }.padding(15).frame(maxWidth: .infinity, alignment: .leading)
        }.textFieldStyle(.roundedBorder).controlSize(.small)
    }

    @ViewBuilder private var tool: some View {
        SectionTitle(studio.tool.label)
        if !studio.canEdit(studio.layer) {
            Label("Show and unlock this layer to edit it.", systemImage: "lock")
                .font(.caption).foregroundStyle(.orange)
        }
        switch studio.tool {
        case .brush, .fill, .rectangle:
            if let prefab = studio.prefab {
                Text(prefab.name).font(.headline)
                Text("\(prefab.objects.count) objects · Click to stamp.").foregroundStyle(.secondary)
            } else if let asset = studio.asset {
                HStack(spacing: 10) {
                    SpritePreview(art: studio.art, item: asset, wind: studio.map.wind)
                        .frame(width: 65, height: 68).padding(6).background(Color.ink, in: RoundedRectangle(cornerRadius: 8))
                    VStack(alignment: .leading) {
                        Text(asset.name).font(.headline)
                        Text("\(asset.width) × \(asset.height) px").font(.caption).foregroundStyle(.secondary)
                        Text(asset.category).font(.caption).foregroundStyle(Color.jade)
                    }
                    Spacer()
                    StudioIcon("star", "Favorite", on: studio.world.favorites.contains(asset.libraryID)) {
                        studio.toggleFavorite(asset.libraryID)
                    }
                }
                if studio.snap && asset.halfTileSnap {
                    Text(studio.map.interior != nil && asset.views != nil
                         ? "Snaps every half tile. Point at a wall edge for a flush fit."
                         : "Snaps every half tile. Turn off snapping for free placement.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if studio.tool == .brush && asset.layer == .terrain {
                    brush
                    Text("Shift-drag for a straight stroke at any angle.").font(.caption).foregroundStyle(.secondary)
                }
                if asset.join && !studio.drawingRoomWalls {
                    Text("Drag horizontally to join adjacent pieces.").font(.caption).foregroundStyle(.secondary)
                }
                if studio.map.interior != nil && asset.mountsOnWall {
                    Text(asset.isRoomWall ? "Drag to connect panels and timber sides. Shift-drag a line or press R to outline a room. Paint an existing panel to change its finish." :
                         "Snap to either half of the wall. Turn off snapping for free placement.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        case .erase:
            Text("Erasing \(studio.layer.rawValue). Choose the target in Layers.")
            if studio.map.interior != nil {
                Text("Terrain cuts out the room. Buildings removes dividers or cuts back the outer wall.")
                    .font(.caption).foregroundStyle(.secondary)
                Button("Erase room footprint") { studio.layer = .terrain; studio.surface?.focus() }
            }
            if !studio.layer.canPlace { brush }
        case .height:
            Picker("Elevation brush", selection: $studio.elevationBrush) {
                ForEach(ElevationBrush.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.segmented).labelsHidden()
            if studio.elevationBrush == .set {
                Stepper("Level  \(studio.elevation)", value: $studio.elevation, in: 0...8)
            }
            brush
            Toggle("Show all height values", isOn: $studio.showHeights)
            Text(studio.elevationBrush == .set
                 ? "Option-drag resets to level 0."
                 : "One level per stroke. Hold Option to reverse.")
                .font(.caption).foregroundStyle(.secondary)
            Text("The upper surface sets the cliff material. Stairs and slopes connect one level.")
                .font(.caption).foregroundStyle(.secondary)
        case .collision:
            Picker("Passage", selection: $studio.passage) {
                ForEach(Passage.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.segmented).labelsHidden()
            brush
            Text("Red blocks movement. Green is open. Reset inherits the surface. Object footprints still apply.")
                .font(.caption).foregroundStyle(.secondary)
        case .gate:
            Text("Drag across the width of a path. Choose the other map and click where the first tile should land. Two-way adds the return trip.")
        case .spawn:
            Text("Click a walkable tile to place the player.")
        case .sample:
            Text("Sample a sprite or tile. Hold Shift for terrain only.")
        default: EmptyView()
        }
    }

    private var brush: some View {
        Stepper("Brush  \(studio.brush) × \(studio.brush)", value: $studio.brush, in: 1...15)
    }

    @ViewBuilder private func tile(_ cell: JadeCell) -> some View {
        let value = studio.map[cell]
        SectionTitle("Cell   \(cell.x), \(cell.y)")
        if studio.map.interior != nil && studio.map.insideRoom(cell) {
            if studio.map.hasPartition(cell) {
                Button("Remove wall") { studio.eraseRoomCell(cell) }.disabled(!studio.canEdit(.buildings))
            }
            Button("Cut out tile") { studio.cutRoom([cell]) }.disabled(!studio.canEdit(.terrain))
        }
        if let base = studio.map.wallBase(at: cell), let style = studio.map.interior {
            let wall = studio.map[base].wallFinish ?? style.wall
            Text(studio.art.entries[wall]?.name ?? wall).font(.headline)
            HStack {
                if let variant = wearVariant(wall) {
                    Button(variant.hasSuffix("_worn") ? "Damage wall" : "Repair wall") {
                        studio.edit { $0[base].wallFinish = variant == style.wall ? nil : variant }
                    }
                }
                if studio.map[base].wallFinish != nil {
                    Button("Use default") { studio.edit { $0[base].wallFinish = nil } }
                }
            }.disabled(!studio.canEdit(.buildings))
        } else if let variant = wearVariant(value.surface) {
            Button(variant.hasSuffix("_worn") ? "Damage floor" : "Repair floor") {
                studio.edit { $0[cell].surface = variant }
            }.disabled(!studio.canEdit(.terrain))
        }
        Text(studio.art.entries[value.surface]?.name ?? value.surface).font(.headline)
        Stepper("Elevation   \(value.height)", value: Binding(get: { value.height }, set: { height in
            studio.edit { $0.tiles[$0.index(cell)].height = height }
        }), in: 0...8).disabled(!studio.canEdit(.terrain))
        Picker("Walkability", selection: Binding(get: { value.blocked }, set: { flag in
            studio.edit { $0.tiles[$0.index(cell)].blocked = flag }
        })) {
            ForEach(Passage.allCases, id: \.self) { Text($0.rawValue).tag($0.flag) }
        }.disabled(!studio.canEdit(.collisions) || studio.map.roomFloor(cell).isNull)
        Button("Paint with this tile") { studio.choose(value.surface) }
    }

    private func wearVariant(_ id: String) -> String? {
        let suffix = ["_worn", "_broken"].first { id.hasSuffix($0) }
        let other = suffix.map { String(id.dropLast($0.count)) } ?? id + "_worn"
        return studio.art.builtins[other] == nil ? nil : other
    }

    @ViewBuilder private var roomSettings: some View {
        Toggle("Interior walls", isOn: Binding(get: { studio.map.interior != nil }, set: { enabled in
            studio.edit { $0.interior = enabled ? JadeInterior() : nil }
        })).disabled(!studio.canEdit(.buildings))
        if let style = studio.map.interior {
            HStack {
                Text("Night ambient light")
                Spacer()
                Text(style.ambient, format: .percent.precision(.fractionLength(0))).monospacedDigit()
            }
            Slider(value: Binding(get: { style.ambient }, set: { value in
                studio.edit { $0.interior?.ambient = value }
            }), in: 0...1, step: 0.05, onEditingChanged: { editing in
                if editing { studio.begin() } else { studio.finish() }
            })
            .accessibilityLabel("Night ambient light")
            .help("Brighten this room at night without a lamp. Fades in at dusk and out at dawn.")
            .disabled(!studio.canEdit(.lighting))
            Picker("Wall finish", selection: Binding(get: { style.wall }, set: { id in
                studio.edit { $0.interior?.wall = id }
            })) {
                ForEach(studio.art.catalog.filter(\.isRoomWall)) { Text($0.name).tag($0.id) }
            }.disabled(!studio.canEdit(.buildings))
            Picker("Timber", selection: Binding(get: { style.timber }, set: { timber in
                studio.edit { $0.interior?.timber = timber }
            })) {
                ForEach(JadeInterior.Timber.allCases, id: \.self) { Text($0.name).tag($0) }
            }.disabled(!studio.canEdit(.buildings))
            HStack {
                Button("Cut out") { studio.choose(JadeInterior.outside) }
                Button("Add floor") {
                    let base = studio.map.base
                    studio.choose(studio.art.entries[base]?.category == "Floors" && base != JadeInterior.outside ? base : "wood")
                }
                Menu("Browse") {
                    ForEach(["Interior walls", "Interior windows", "Wall hangings", "Floors",
                             "Damaged walls", "Damaged floors"], id: \.self) { category in
                        Button(category) {
                            studio.libraryTab = 0
                            studio.query = ""
                            studio.category = category
                        }
                    }
                }
            }
            Button("Draw wall") { studio.choose(style.wall) }
            Text("Erase floor with E to reshape the room. R fills a floor rectangle or outlines walls. Place a travel zone on the edge for an exit.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var mapSettings: some View {
        HStack {
            SectionTitle("Location")
            Spacer()
            Button("Duplicate") { studio.add(studio.map.duplicate()) }.buttonStyle(.plain).foregroundStyle(Color.jade)
        }
        TextField("Map name", text: mapField(\.name))
        TextField("Group · e.g. Old town", text: mapField(\.group))
        Toggle("Ready for publication", isOn: mapField(\.published))
        HStack {
            if studio.active == studio.world.start {
                Label("Starting map", systemImage: "house.fill").foregroundStyle(Color.jade)
            } else {
                Button("Set as starting map") {
                    let id = studio.active
                    studio.change { $0.start = id }
                }
            }
            Spacer()
            Text("\(studio.map.objects.count) objects").font(.caption).foregroundStyle(.secondary)
        }
        if !studio.map.standable(studio.map.spawn.centre) {
            Label("Spawn is blocked", systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
        }
        Divider()
        roomSettings
        Divider()
        SectionTitle("Wind")
        Picker("Wind", selection: mapField(\.wind)) {
            ForEach(JadeWind.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.segmented).labelsHidden()
        .help("Controls plants, hanging lanterns and laundry on this map. Fire and water animate independently.")
        if studio.map.tiles.contains(where: { JadeGround.grasses.contains($0.surface) }) {
            Divider()
            HStack {
                SectionTitle("Grass detail")
                Spacer()
                Button {
                    studio.edit { $0.meadow.seed &+= UInt32.random(in: 1...UInt32.max) }
                } label: {
                    Label("Shuffle", systemImage: "dice")
                }
                .help("Redistribute grass details across this map without changing the terrain.")
                .disabled(!studio.canEdit(.terrain))
            }
            Picker("Grass detail", selection: mapField(\.meadow.growth)) {
                ForEach(JadeMeadow.Growth.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented).labelsHidden().disabled(!studio.canEdit(.terrain))
        }
        if studio.tool == .select && studio.selection.isEmpty && studio.selectedGate == nil {
            Divider()
            HStack {
                SectionTitle("Connections")
                Spacer()
                StudioIcon("plus", "Draw a new entrance or exit") { studio.use(.gate) }
            }
            ForEach(studio.map.gates) { gate in
                if let other = studio.world.map(gate.destination) {
                    Button { studio.selectGate(gate.id) } label: {
                        HStack {
                            Image(systemName: gate.returnID == nil ? "arrow.right" : "arrow.left.arrow.right")
                                .foregroundStyle(Color.jade)
                            Text(other.name).lineLimit(1)
                            Spacer()
                            Text("\(gate.cell.x), \(gate.cell.y)").monospacedDigit().foregroundStyle(.secondary)
                            Image(systemName: "chevron.right")
                        }.padding(10).background(Color.raised, in: RoundedRectangle(cornerRadius: 7))
                    }.buttonStyle(.plain)
                }
            }
            if studio.map.gates.isEmpty { Text("Draw a zone with T to link another map.").foregroundStyle(.secondary) }
            Divider()
            Text("Shift-click to add objects. Option-click to cycle overlapping pieces. Space-drag to pan.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

private struct ObjectEditor: View {
    let studio: Studio
    let object: JadeObject

    private func field<T>(_ path: WritableKeyPath<JadeObject, T>) -> Binding<T> {
        Binding(get: { object[keyPath: path] }, set: { value in studio.editSelection { $0[keyPath: path] = value } })
    }

    var body: some View {
        let count = studio.selection.count
        Group {
            HStack {
                SectionTitle(count == 1 ? "Object" : "\(count) objects")
                Spacer()
                if count == 1, let views = studio.art.entries[object.asset]?.views,
                   let index = views.firstIndex(of: object.asset) {
                    StudioIcon("rotate.right", "Rotate furniture") {
                        studio.turnFurniture(object, to: views[(index + 1) % views.count])
                    }
                }
                StudioIcon("arrow.left.and.right", "Flip horizontal  F") {
                    studio.editSelection { $0.flipped.toggle() }
                }
                StudioIcon("trash", "Delete") { studio.deleteSelection() }
            }
            if count == 1, let entry = studio.art.entries[object.asset] {
                HStack {
                    SpritePreview(art: studio.art, item: entry, wind: studio.map.wind)
                        .frame(width: 55, height: 55)
                    Text(entry.name).font(.headline)
                }
                pair("X", field(\.point.x), "Y", field(\.point.y))
            }
            Picker("Layer", selection: field(\.layer)) {
                ForEach(JadeLayer.allCases.filter(\.canPlace), id: \.self) { Text($0.rawValue.capitalized).tag($0) }
            }
            Stepper("Depth offset   \(Int(object.depth))", value: field(\.depth), in: -500...500)
            HStack {
                Button("Save Prefab…") { studio.sheet = .prefab }
                Button("Duplicate") { studio.paste(studio.selectedObjects, shift: CGPoint(x: 24, y: 0)) }
            }
        }
        Group {
            Divider()
            Toggle("Collision footprint", isOn: Binding(get: { !object.block.isEmpty }, set: { enabled in
                studio.editSelection { $0.block = enabled ? CGRect(x: -10, y: -9, width: 20, height: 9) : .zero }
            }))
            if !object.block.isEmpty {
                pair("W", field(\.block.size.width), "H", field(\.block.size.height))
                pair("ΔX", field(\.block.origin.x), "ΔY", field(\.block.origin.y))
            }
            TextField("Interaction text · e.g. 茶馆", text: field(\.interaction))
            if !object.interaction.isEmpty { pair("ΔX", field(\.offset.x), "ΔY", field(\.offset.y)) }
            Divider()
            Toggle("Emit light", isOn: Binding(get: { object.light != nil }, set: { enabled in
                studio.editSelection { $0.light = enabled ? JadeLight() : nil }
            }))
            if let light = object.light { lightEditor(light) }
        }
    }

    private func pair(_ a: String, _ x: Binding<CGFloat>, _ b: String, _ y: Binding<CGFloat>) -> some View {
        func number(_ value: Binding<CGFloat>) -> Binding<Double> {
            Binding(get: { Double(value.wrappedValue) }, set: { value.wrappedValue = CGFloat(min(9999, max(-9999, $0))) })
        }
        return HStack {
            Text(a).foregroundStyle(.secondary)
            TextField(a, value: number(x), format: .number.precision(.fractionLength(0)))
            Text(b).foregroundStyle(.secondary)
            TextField(b, value: number(y), format: .number.precision(.fractionLength(0)))
        }
    }

    @ViewBuilder private func lightEditor(_ light: JadeLight) -> some View {
        ColorPicker("Light color", selection: Binding(get: { Color(cgColor: JadeRenderer.color(light.color)) }, set: { color in
            guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return }
            let hex = String(format: "#%02X%02X%02X", Int(rgb.redComponent * 255),
                             Int(rgb.greenComponent * 255), Int(rgb.blueComponent * 255))
            studio.editSelection { $0.light?.color = hex }
        }), supportsOpacity: false)
        slider("Radius", \.radius, light, 4...240)
        slider("Intensity", \.intensity, light, 0...1)
        slider("Softness", \.softness, light, 0...1)
        Toggle("Night only", isOn: Binding(get: { light.night }, set: { value in studio.editSelection { $0.light?.night = value } }))
    }

    private func slider(_ label: String, _ path: WritableKeyPath<JadeLight, Double>, _ light: JadeLight,
                        _ range: ClosedRange<Double>) -> some View {
        HStack {
            Text(label).frame(width: 59, alignment: .leading)
            Slider(value: Binding(get: { light[keyPath: path] }, set: { value in
                studio.editSelection { $0.light?[keyPath: path] = value }
            }), in: range, onEditingChanged: { editing in
                if editing { studio.begin() } else { studio.finish() }
            })
            Text(light[keyPath: path], format: .number.precision(.fractionLength(range.upperBound > 1 ? 0 : 2)))
                .monospacedDigit().frame(width: 36)
        }
    }
}

private struct GateEditor: View {
    let studio: Studio
    let gate: JadeGate
    @State private var expanded = false
    private var paired: Bool { gate.returnID != nil }
    private var count: Int { gate.columns * gate.rows }

    var body: some View {
        if let target = studio.world.map(gate.destination) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionTitle("Travel zone")
                    Spacer()
                    Text("\(gate.columns) × \(gate.rows)").monospacedDigit().foregroundStyle(.secondary)
                    StudioIcon("trash", paired ? "Remove both ends" : "Remove zone") { studio.deleteSelection() }
                }
                Picker("To", selection: Binding(get: { gate.destination }, set: { id in
                    if id != gate.destination, let next = studio.world.map(id) {
                        studio.editGate { $0.aim(from: studio.map, to: next) }
                    }
                })) {
                    ForEach(studio.world.maps) { map in Text(map.name + (map.published ? "" : " · Draft")).tag(map.id) }
                }
                Picker("Direction", selection: Binding(get: { paired }, set: studio.setTwoWay)) {
                    Text("One-way").tag(false)
                    Text("Two-way").tag(true)
                }.pickerStyle(.segmented).labelsHidden()
                .help("Two-way links these tiles in both directions. Switching to one-way removes the return zone.")
                if count > 1 {
                    if !gate.canMatch(in: target) {
                        Text("Only a single arrival fits on this map.").font(.caption).foregroundStyle(.orange)
                    } else if !paired {
                        Toggle("Match tiles in order", isOn: Binding(get: { gate.matchesTiles }, set: { match in
                            studio.editGate { $0.matchTiles = match ? true : nil }
                        }))
                    }
                }
                HStack {
                    SectionTitle("Arrival")
                    Spacer()
                    if let edge = gate.oppositeEdge(from: studio.map, to: target) {
                        Button("Opposite edge") { studio.editGate { $0.arrival = edge } }
                    }
                    StudioIcon("arrow.up.left.and.arrow.down.right", "Choose on a larger map") { expanded = true }
                        .popover(isPresented: $expanded, arrowEdge: .leading) {
                            ArrivalPicker(studio: studio, gate: gate, target: target)
                        }
                }
                ArrivalMap(art: studio.art, gate: gate, target: target) { point in
                    studio.editGate { $0.arrival = point }
                }
                .aspectRatio(target.bounds.width / target.bounds.height, contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: 148)
                .background(Color.ink)
                Text(gate.matchesTiles && count > 1 ? "Click the first tile. The others follow in order." : "Click a tile to set the arrival.")
                    .font(.caption).foregroundStyle(.secondary)
                HStack(spacing: 14) {
                    Stepper("X   \(gate.arrival.x)", value: Binding(get: { gate.arrival.x }, set: { x in
                        studio.editGate { $0.arrival.x = x }
                    }), in: 0...(target.columns - gate.arrivalColumns))
                    Stepper("Y   \(gate.arrival.y)", value: Binding(get: { gate.arrival.y }, set: { y in
                        studio.editGate { $0.arrival.y = y }
                    }), in: 0...(target.rows - gate.arrivalRows))
                }.monospacedDigit()
                routes
                if let issue = gate.obstruction(from: studio.map, to: target) {
                    Label(issue, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                }
                HStack {
                    if (2...64).contains(count) {
                        Button("Split by tile") { studio.splitGate() }
                            .help("Turn this zone into \(count) separately editable connections")
                    }
                    Spacer()
                    Button(paired ? "Edit return →" : "Open map →") {
                        studio.switchMap(target.id)
                        if let back = gate.returnID { studio.selectGate(back) }
                    }
                }
            }.disabled(!studio.canEdit(.travel))
        }
    }

    private var routes: some View {
        VStack(spacing: 5) {
            ForEach(0..<(count > 4 ? 2 : count), id: \.self) { row in
                let i = count > 4 && row == 1 ? count - 1 : row
                let start = JadeCell(gate.cell.x + i % gate.columns, gate.cell.y + i / gate.columns)
                let end = gate.landing(from: start)
                HStack {
                    Text("\(i + 1)").bold().frame(width: 19, height: 18)
                        .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 4))
                    Spacer()
                    Text("\(start.x), \(start.y)")
                    Spacer()
                    Image(systemName: paired ? "arrow.left.arrow.right" : "arrow.right").foregroundStyle(.secondary)
                    Spacer()
                    Text("\(end.x), \(end.y)")
                    Spacer()
                }
            }
            if count > 4 { Text("First and last of \(count) tiles").foregroundStyle(.secondary) }
        }.font(.caption.monospacedDigit()).padding(8).background(Color.raised, in: RoundedRectangle(cornerRadius: 7))
    }
}

struct LayersPanel: View {
    @Bindable var studio: Studio
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                SectionTitle("Layers")
                Spacer()
                StudioIcon("shield", "Collision overlay", on: studio.collisionVisible) { studio.showCollision.toggle() }
                StudioIcon("point.topleft.down.to.point.bottomright.curvepath", "Travel overlay", on: studio.gatesVisible) { studio.showTravel.toggle() }
            }.padding(.horizontal, 14).frame(height: 37)
            ScrollView {
                VStack(spacing: 1) {
                    ForEach(JadeLayer.allCases.reversed(), id: \.self) { layer in
                        let locked = studio.locked.contains(layer), hidden = studio.hidden.contains(layer)
                        HStack(spacing: 2) {
                            Button {
                                studio.layer = layer
                                studio.clearSelection()
                                if layer == .collisions { studio.use(.collision) }
                                else if layer == .travel { studio.use(.gate) }
                                else if layer == .characters { studio.use(.select); studio.libraryTab = 2 }
                                else if studio.tool != .erase { studio.use(.select) }
                            } label: {
                                Label(layer.rawValue.capitalized, systemImage: layer.symbol)
                                    .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                            }.opacity(hidden ? 0.44 : 1).buttonStyle(.plain)
                            if layer == .characters {
                                Text("\(studio.residents.count)").font(.caption).foregroundStyle(.secondary)
                            } else if layer.canPlace {
                                Text("\(studio.map.objects.filter { $0.layer == layer }.count)").font(.caption)
                                    .foregroundStyle(.secondary).monospacedDigit()
                            }
                            StudioIcon(locked ? "lock.fill" : "lock.open", "Lock layer", on: locked) {
                                if locked { studio.locked.remove(layer) } else { studio.locked.insert(layer); studio.clearSelection() }
                            }
                            StudioIcon(hidden ? "eye.slash" : "eye", "Show layer", on: !hidden) {
                                if hidden { studio.hidden.remove(layer) } else { studio.hidden.insert(layer); studio.clearSelection() }
                            }
                        }
                        .font(.system(size: 12))
                        .padding(.leading, 8)
                        .background(studio.layer == layer ? Color.jade.opacity(0.10) : .clear, in: RoundedRectangle(cornerRadius: 6))
                    }
                }.padding(.horizontal, 7)
            }
        }
    }
}
