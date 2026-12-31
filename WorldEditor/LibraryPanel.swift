import SwiftUI

/// Library-only cutouts. The inspector, brushes and imported sheets still
/// show their exact source rectangles. Build once per studio, not per redraw.
struct TerrainSwatches {
    private var images: [String: CGImage] = [:]
    subscript(_ id: String) -> CGImage? { images[id] }

    init(_ textures: JadeGround.Textures) {
        for (id, faces) in textures.samples where !faces.isEmpty {
            images[id] = Self.cutout(id, faces)
        }
    }

    private static func cutout(_ id: String, _ faces: [[UInt32]]) -> CGImage? {
        let w = 38, h = 34
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8,
                                  bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: JadeGround.bitmapInfo), let data = ctx.data else { return nil }
        ctx.clear(CGRect(x: 0, y: 0, width: w, height: h))
        let pixels = data.assumingMemoryBound(to: UInt32.self)
        let seed = id.utf8.reduce(UInt32(5381)) { ($0 &* 33) ^ UInt32($1) }
        let grass = JadeGround.grasses.contains(id)
        // A full tile in the centre with just a few pixels of neighbouring
        // variants. Show grass at its most recognisable, with flowers/blades.
        let count = grass ? max(1, faces.count / 3) : faces.count
        let variants = faces.suffix(count)
        for y in 1..<(h-1) {
            for x in 1..<(w-1) {
                let grain = JadeGround.hash(x, y, seed)
                let u = max(0, abs(Double(x) - 18.5) - 6)
                let v = max(0, abs(Double(y) - 16.5) - 4)
                let edge = 9.4 - (u*u + v*v).squareRoot()
                    + JadeGround.noise(x, y, 7, seed) * 3
                    + JadeGround.noise(x, y, 3, seed ^ 47) * 2
                    + Double(Int(grain % 9) - 4) * 0.21
                let blade = grass && y < h/2 && JadeGround.hash(x, y/5, seed) % 4 == 0
                guard edge > (blade ? -2 : 0) || (edge > -2.5 && grain % 9 == 0) else { continue }
                let px = x + jadeUnit - (w - jadeUnit)/2, py = y + jadeUnit - (h - jadeUnit)/2
                let roll = JadeGround.hash(px / jadeUnit, py / jadeUnit, seed)
                let face = variants[variants.startIndex + Int(roll) % count]
                let sample = face[(py % jadeUnit) * jadeUnit + px % jadeUnit]
                let rim = edge < 1.5 ? (y < h/2 ? 23 : -32) : 0
                let shade = Int(JadeGround.noise(x, y, 9, seed ^ 89) * 14)
                pixels[y*w+x] = JadeGround.shade(sample, rim + shade)
            }
        }
        return ctx.makeImage()
    }
}

struct SpritePreview: View {
    let art: JadeArt
    let item: JadeAsset
    var wind: JadeWind?
    var body: some View {
        if wind != nil && item.fps > 0 && !item.join && item.frames.count > 1 {
            TimelineView(.animation(minimumInterval: 1 / min(item.fps, 24))) { timeline in
                frame(timeline.date.timeIntervalSinceReferenceDate)
            }
        } else {
            frame(0)
        }
    }

    @ViewBuilder private func frame(_ seconds: Double) -> some View {
        if let image = art.placedSprite(item, at: .zero, seconds: seconds, wind: wind ?? .still)?.image {
            Image(decorative: image, scale: 1)
                .resizable().interpolation(.none).aspectRatio(contentMode: .fit)
        }
    }
}

struct LibraryPanel: View {
    @Bindable var studio: Studio
    @State private var deleting: UUID?

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Picker("Library", selection: $studio.libraryTab) {
                    Text("Assets").tag(0)
                    Text("Maps").tag(1)
                    Text("Cast").tag(2)
                }.pickerStyle(.segmented).labelsHidden().help("Assets, maps and characters")
                StudioIcon("plus", ["Import a PNG sprite or tileset", "New map", "New character"][studio.libraryTab]) {
                    if studio.libraryTab == 0 { studio.pickImage() }
                    else if studio.libraryTab == 1 { studio.sheet = .newMap }
                    else { studio.characterDraft = JadeCharacter() }
                }
            }.padding(.horizontal, 10).padding(.top, 8)
            if studio.libraryTab == 0 { library }
            else if studio.libraryTab == 1 { maps }
            else { CharacterLibrary(studio: studio) }
        }
        .onChange(of: studio.libraryTab) { _, value in
            if value != 2 { studio.placingCharacter = nil }
        }
        .alert("Remove map?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })) {
            Button("Remove", role: .destructive) { if let deleting { studio.removeMap(deleting) } }
            Button("Cancel", role: .cancel) {}
        }
    }

    var filtered: [JadeAsset] {
        var assets = studio.available
        let group = studio.category
        if group == "Bedroom" {
            let beds = assets.filter { $0.category == group && $0.id.contains("bed") }
            assets = beds + assets.filter { $0.category == group && !$0.id.contains("bed") }
        }
        // Keep older projects' individually favorited or collected chair views accessible.
        let saved = group == "Favorites" ? studio.world.favorites : studio.world.collections[group] ?? []
        assets += saved.compactMap { studio.art.entries[$0] }.filter { $0.id != $0.libraryID }
        if studio.category == "All" && studio.query.isEmpty {
            let kit = ["grass", "path", "water", "n_camphor", "n_cherry", "n_willow", "n_bamboo_grove",
                       "n_hydrangea", "n_lotus", "a_wall_tea", "a_roof_jade_hip", "a_door_red",
                       "s_lantern_post", "s_stall_fruit", "s_boat_canopy", "i_sofa_jade", "i_tea_cabinet", "i_fireplace"]
            let ids = Set(kit)
            return kit.compactMap { studio.art.entries[$0] } + assets.filter { !ids.contains($0.id) }
        }
        return assets.filter { asset in
            let matches = group == "All" || group == asset.category
                || (group == "Walls" && asset.isRoomWall)
                || (group == "Favorites" && studio.world.favorites.contains(asset.id))
                || (studio.world.collections[group]?.contains(asset.id) == true)
            var aliases = asset.category == "Giant trees" ? "huge tree large tree" : ""
            if asset.isRoomWall {
                aliases += " interior walls"
                if asset.id.hasPrefix("a_inside_ivory") { aliases += " lime wash" }
            }
            return matches && (studio.query.isEmpty || "\(asset.name) \(asset.id) \(asset.category) \(aliases)".localizedCaseInsensitiveContains(studio.query))
        }
    }

    private var library: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search \(studio.available.count) assets", text: $studio.query)
                    .textFieldStyle(.plain)
                if !studio.query.isEmpty { Button { studio.query = "" } label: { Image(systemName: "xmark.circle.fill") }.buttonStyle(.plain) }
            }.padding(8).background(Color.ink, in: RoundedRectangle(cornerRadius: 8)).padding(.horizontal, 12)
            HStack(spacing: 3) {
                Picker("Category", selection: $studio.category) {
                    Text("All assets").tag("All")
                    Text("Favorites").tag("Favorites")
                    Text("Prefabs").tag("Prefabs")
                    Divider()
                    ForEach(Set(studio.available.map(\.category)).sorted(), id: \.self) { Text($0).tag($0) }
                    if !studio.world.collections.isEmpty {
                        Divider()
                        ForEach(studio.world.collections.keys.sorted(), id: \.self) { Text($0).tag($0) }
                    }
                }.labelsHidden()
                StudioIcon("star.fill", "Favorites", on: studio.category == "Favorites") {
                    studio.category = studio.category == "Favorites" ? "All" : "Favorites"
                }
                StudioIcon("folder.badge.plus", "New collection") { studio.sheet = .collection }
            }.padding(.horizontal, 12)
            if studio.tool == .select, studio.selection.count == 1,
               let object = studio.selectedObjects.first, let item = studio.art.entries[object.asset],
               item.views != nil {
                facings(item, object: object).disabled(!studio.canEdit(object.layer))
            } else if studio.tool == .brush, studio.prefab == nil, let item = studio.asset, item.views != nil {
                facings(item, object: nil)
            }
            Divider()
            ScrollView {
                if studio.category == "Prefabs" {
                    prefabs
                } else {
                    let results = filtered
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 75, maximum: 130), spacing: 8)], spacing: 9) {
                        ForEach(results) { asset in
                            card(asset)
                        }
                    }
                    .padding(.horizontal, 11).padding(.vertical, 5)
                    if results.isEmpty {
                        Text("No matches. Right-click an asset to favorite it or add it to a collection.")
                            .foregroundStyle(.secondary).padding()
                    }
                }
            }
            .id(studio.category + studio.query)
            Divider()
            HStack {
                Button("Import PNG…") { studio.pickImage() }
                Spacer()
                Button("Prefabs · \(studio.world.prefabs.count)") { studio.category = "Prefabs"; studio.query = "" }
            }.buttonStyle(.plain).font(.caption).foregroundStyle(.secondary).padding(.horizontal, 14).padding(.bottom, 12)
        }
    }

    private func facings(_ item: JadeAsset, object: JadeObject?) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(object == nil ? "Place facing" : "Rotate selection")
                .font(.caption.weight(.medium)).foregroundStyle(.secondary)
            HStack(spacing: 4) {
                ForEach(Array((item.views ?? []).enumerated()), id: \.element) { index, id in
                    if let variant = studio.art.entries[id] {
                        Button {
                            if let object { studio.turnFurniture(object, to: id) }
                            else { studio.choose(id) }
                        } label: {
                            VStack(spacing: 3) {
                                SpritePreview(art: studio.art, item: variant).frame(height: 34)
                                Text(["Front", "Right", "Back", "Left"][index]).font(.caption2)
                            }
                            .frame(maxWidth: .infinity).padding(.vertical, 5)
                            .background(id == item.id ? Color.white.opacity(0.16) : Color.ink,
                                        in: RoundedRectangle(cornerRadius: 6))
                            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(
                                id == item.id ? .white.opacity(0.6) : .clear))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(id == item.id ? .isSelected : [])
                        .onDrag { NSItemProvider(object: id as NSString) }
                    }
                }
            }
        }.padding(.horizontal, 12)
    }

    private func card(_ asset: JadeAsset) -> some View {
        let on = studio.prefabID == nil && (studio.asset?.libraryID == asset.id || studio.stamp == asset.id)
        let preview = on ? studio.asset ?? asset : asset
        let favorite = studio.world.favorites.contains(asset.id)
        return Button { studio.choose(preview.id) } label: {
            VStack(spacing: 5) {
                Group {
                    if let patch = studio.swatches[asset.id] {
                        Image(decorative: patch, scale: 1)
                            .resizable().interpolation(.none).aspectRatio(contentMode: .fit)
                    } else {
                        SpritePreview(art: studio.art, item: preview)
                    }
                }
                .padding(5).frame(maxWidth: .infinity, minHeight: 68, maxHeight: 68)
                .overlay(alignment: .topTrailing) {
                    if favorite { Image(systemName: "star.fill").font(.caption2).foregroundStyle(Color.jade) }
                }
                Text(preview.name).font(.system(size: 11, weight: .medium)).lineLimit(2)
                    .multilineTextAlignment(.center).allowsTightening(true)
                    .fixedSize(horizontal: false, vertical: true).frame(height: 30, alignment: .top)
                    .foregroundStyle(on ? Color.jade : .white.opacity(0.78))
            }
            .padding(6)
            .background(on ? Color.jade.opacity(0.09) : .raised, in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(on ? Color.jade : .clear, lineWidth: 1.4))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("\(asset.name) · \(asset.category) · \(preview.width)×\(preview.height) px")
        .onDrag { NSItemProvider(object: preview.id as NSString) }
        .contextMenu {
            Button(favorite ? "Remove Favorite" : "Add Favorite") { studio.toggleFavorite(asset.id) }
            ForEach(studio.world.collections.keys.sorted(), id: \.self) { name in
                let contains = studio.world.collections[name]?.contains(asset.id) == true
                Button(contains ? "Remove from \(name)" : "Add to \(name)") {
                    studio.change {
                        if contains { $0.collections[name]?.removeAll { $0 == asset.id } }
                        else { $0.collections[name]?.append(asset.id) }
                    }
                }
            }
        }
    }

    private var prefabs: some View {
        VStack(spacing: 10) {
            ForEach(studio.world.prefabs.filter { studio.query.isEmpty || $0.name.localizedCaseInsensitiveContains(studio.query) }) { prefab in
                Button { studio.stampPrefab(prefab.id) } label: {
                    VStack(alignment: .leading) {
                        Canvas { context, size in
                            let items = prefab.objects.sorted { $0.z < $1.z }
                            var rect = CGRect.null
                            for item in items {
                                if let entry = studio.art.entries[item.asset] { rect = rect.union(item.bounds(entry)) }
                            }
                            guard !rect.isNull else { return }
                            let scale = min(size.width / rect.width, size.height / rect.height)
                            context.withCGContext { cg in
                                cg.interpolationQuality = .none
                                cg.translateBy(x: size.width / 2, y: size.height / 2)
                                cg.scaleBy(x: scale, y: scale)
                                cg.translateBy(x: -rect.midX, y: -rect.midY)
                                for item in items {
                                    if let entry = studio.art.entries[item.asset], let image = studio.art.image(item.asset) {
                                        cg.jadeImage(image, in: item.bounds(entry), mirror: item.flipped)
                                    }
                                }
                            }
                        }.frame(height: 96)
                        Text(prefab.name).font(.headline)
                    }.padding(10).background(studio.prefabID == prefab.id ? Color.jade.opacity(0.17) : .raised,
                                              in: RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .onDrag { NSItemProvider(object: prefab.id.uuidString as NSString) }
                .contextMenu {
                    Button("Delete Prefab", role: .destructive) {
                        if studio.prefabID == prefab.id { studio.prefabID = nil }
                        studio.change { $0.prefabs.removeAll { $0.id == prefab.id } }
                    }
                }
            }
            Text("Select objects, then press ⌘K to save them together. Each copy stays editable.")
                .font(.caption).foregroundStyle(.secondary)
        }.padding(12)
    }

    private var maps: some View {
        VStack(spacing: 10) {
            mapList
            Button { studio.sheet = .newMap } label: { Label("New Map", systemImage: "plus").frame(maxWidth: .infinity) }
            let pending = studio.pendingMaps
            if !pending.isEmpty {
                Button { studio.importPendingMaps() } label: {
                    Label("Import Maps (\(pending.count))", systemImage: "tray.and.arrow.down")
                        .frame(maxWidth: .infinity)
                }
                .help("Save these drafts to this project once:\n" + pending.map(\.name).joined(separator: "\n"))
            }
            Button { studio.publish() } label: {
                Label("Publish \(studio.world.maps.filter(\.published).count) ready maps…", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }.buttonStyle(.borderedProminent).padding(.bottom, 12)
        }.padding(.horizontal, 6)
    }

    private var mapList: some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Set(studio.world.maps.map(\.group)).sorted(), id: \.self) { group in
                        SectionTitle(group.isEmpty ? "Locations" : group).padding(.vertical, 8)
                        ForEach(studio.world.maps.filter { $0.group == group }) { map in
                            HStack {
                                Button { studio.switchMap(map.id) } label: {
                                    HStack(spacing: 9) {
                                        Image(systemName: studio.world.start == map.id ? "house.fill" : "map")
                                            .foregroundStyle(studio.active == map.id ? Color.jade : .secondary)
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(map.name).fontWeight(.medium).lineLimit(1)
                                            Text("\(map.published ? "Ready" : "Draft")  ·  \(map.columns) × \(map.rows)")
                                                .font(.caption).foregroundStyle(map.published ? Color.jade : .secondary)
                                        }
                                        Spacer()
                                    }.contentShape(Rectangle())
                                }.buttonStyle(.plain)
                                Menu {
                                    Button(map.published ? "Move to Drafts" : "Mark Ready") {
                                        studio.switchMap(map.id)
                                        studio.edit { $0.published.toggle() }
                                    }
                                    Button("Set Starting Map") { studio.change { $0.start = map.id } }
                                    Button("Duplicate") { studio.add(map.duplicate()) }
                                    Button("Remove…", role: .destructive) { deleting = map.id }.disabled(studio.world.maps.count == 1)
                                } label: { Image(systemName: "ellipsis") }
                                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                            }
                            .padding(10).background(studio.active == map.id ? Color.jade.opacity(0.11) : .raised,
                                                     in: RoundedRectangle(cornerRadius: 8))
                            .id(map.id)
                            if studio.active == map.id {
                                ForEach(map.gates) { gate in
                                    Button {
                                        studio.selectGate(gate.id)
                                    } label: {
                                        HStack {
                                            Image(systemName: gate.returnID == nil ? "arrow.right" : "arrow.left.arrow.right")
                                            Text(studio.world.map(gate.destination)?.name ?? "Missing destination").lineLimit(1)
                                            Spacer()
                                            Text("\(gate.cell.x), \(gate.cell.y)").monospacedDigit()
                                        }
                                        .font(.caption).foregroundStyle(studio.selectedGate == gate.id ? Color.jade : .secondary)
                                    }.buttonStyle(.plain).padding(.leading, 18).padding(.vertical, 3)
                                }
                            }
                        }
                    }
                }.padding(.horizontal, 12)
            }
            .onChange(of: studio.world.maps.count) { old, new in
                if new > old { reader.scrollTo(studio.active, anchor: .center) }
            }
        }
    }
}

extension Studio {
    func toggleFavorite(_ id: String) {
        change { world in
            if world.favorites.contains(id) { world.favorites.removeAll { $0 == id } }
            else { world.favorites.append(id) }
        }
    }
}
