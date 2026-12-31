import SwiftUI

enum ShiftScope: String, CaseIterable {
    case always = "All day", morning = "Morning", midday = "Midday"
    case golden = "Late afternoon", night = "Night", day = "Daylight"
    var times: [JadeTime] {
        switch self {
        case .morning: [.morning]
        case .midday: [.midday]
        case .golden: [.golden]
        case .night: [.night]
        case .day: [.morning, .midday, .golden]
        case .always: JadeTime.allCases
        }
    }
}

extension Studio {
    var residents: [JadeResident] { world.residents(in: map, time: map.time) }
    var resident: JadeResident? { residents.first { $0.id == selectedCharacter } }
    var placing: JadeCharacter? { world.characters.first { $0.id == placingCharacter } }

    func characterAt(_ point: CGPoint) -> JadeResident? {
        guard canEdit(.characters), map.bounds.contains(point) else { return nil }
        return residents.filter { $0.bounds.insetBy(dx: 3, dy: -2).contains(point) }.max { $0.point.y < $1.point.y }
    }

    func saveCharacter(_ value: JadeCharacter) throws {
        try value.validate()
        for shift in value.schedule {
            guard let target = world.map(shift.mapID) else { throw JadeIssue("Choose an existing map.") }
            if let issue = world.placementIssue(shift.cell, in: target, at: shift.time, excluding: value.id) {
                throw JadeIssue("\(shift.time.rawValue) · \(target.name): \(issue)")
            }
        }
        change { world in
            var cast = world.characters
            if let index = cast.firstIndex(where: { $0.id == value.id }) { cast[index] = value }
            else { cast.append(value) }
            world.characters = cast
        }
        libraryTab = 2
        clearSelection()
        if residents.contains(where: { $0.id == value.id }) { selectedCharacter = value.id }
    }

    func beginPlacement(_ character: JadeCharacter) {
        use(.select)
        clearSelection()
        libraryTab = 2
        layer = .characters
        placingCharacter = character.id
    }

    func placeCharacter(_ id: UUID, at cell: JadeCell, scope: ShiftScope? = nil, quietly: Bool = false) {
        guard canEdit(.characters), var npc = world.characters.first(where: { $0.id == id }) else { return }
        // Dragging an existing resident only edits the displayed shift.
        let times = scope?.times ?? [map.time]
        for time in times {
            if let issue = world.placementIssue(cell, in: map, at: time, excluding: id) {
                if !quietly { error = "\(time.rawValue): \(issue)" }
                return
            }
            if npc.shift(time)?.mapID != active || npc.shift(time)?.cell != cell {
                npc.setShift(time, map: map, cell: cell)
            }
        }
        let index = self.index
        change { world in
            if !times.contains(world.maps[index].time) { world.maps[index].time = times[0] }
            if let i = world.characters.firstIndex(where: { $0.id == id }) { world.characters[i] = npc }
        }
        clearSelection()
        layer = .characters
        selectedCharacter = id
    }

    func unplaceCharacter(_ id: UUID) {
        guard canEdit(.characters) else { return }
        let time = map.time, source = active
        change { world in
            guard let i = world.characters.firstIndex(where: { $0.id == id }) else { return }
            world.characters[i].schedule.removeAll { $0.time == time && $0.mapID == source }
        }
        clearSelection()
    }
}

struct VillagerSprite: View {
    let look: JadeAppearance
    var height: CGFloat = 52
    var body: some View {
        Image(decorative: look.sprite(), scale: 1)
            .resizable().interpolation(.none).scaledToFit().frame(width: height*0.65, height: height)
    }
}

struct CharacterLibrary: View {
    @Bindable var studio: Studio
    @State private var search = ""
    @State private var removing: JadeCharacter?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionTitle("Characters · \(studio.world.characters.count)")
                Spacer()
                Text(studio.map.time.rawValue).font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Name or occupation", text: $search).textFieldStyle(.plain)
            }.padding(8).background(Color.ink, in: RoundedRectangle(cornerRadius: 7))
            Picker("Place for", selection: $studio.placementScope) {
                ForEach(ShiftScope.allCases, id: \.self) { scope in
                    Text(scope.rawValue).tag(scope)
                }
            }.controlSize(.small)
            if !studio.placementScope.times.contains(studio.map.time) {
                Text("Placing will show \(studio.placementScope.times[0].rawValue.lowercased()).")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if !studio.canEdit(.characters) {
                Label("Show and unlock Characters to place or edit.", systemImage: "lock")
                    .font(.caption).foregroundStyle(.secondary)
            }
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(studio.world.characters.filter {
                        search.isEmpty || "\($0.name) \($0.occupation)".localizedCaseInsensitiveContains(search)
                    }) { npc in
                        card(npc)
                    }
                    if studio.world.characters.isEmpty {
                        Text("Create your first villager or start with the tea house merchant.")
                            .font(.callout).foregroundStyle(.secondary).padding(.vertical, 18)
                    }
                }
            }
            Button("Add Anji villagers") {
                do { try studio.addAnji(); search = "" }
                catch { studio.error = error.localizedDescription }
            }
            .disabled(!studio.canEdit(.characters))
            .help("Place five villagers with editable schedules, dialogue and shops. Existing names are skipped.")
            if !studio.world.characters.contains(where: { $0.name == "林梅 · Lin Mei" }) {
                Button("Add sample · Lin Mei") {
                    studio.characterDraft = StarterWorld.teaMerchant(in: studio.world)
                }
            }
            Button { studio.characterDraft = JadeCharacter() } label: {
                Label("New Character", systemImage: "person.badge.plus").frame(maxWidth: .infinity)
            }.controlSize(.large)
        }.padding(.horizontal, 12).padding(.bottom, 12)
        .alert("Delete character and all shifts?", isPresented: Binding(
            get: { removing != nil }, set: { if !$0 { removing = nil } }
        )) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {
                let id = removing?.id
                studio.change { $0.characters.removeAll { $0.id == id } }
                studio.clearSelection()
            }
        }
    }

    private func card(_ npc: JadeCharacter) -> some View {
        let shift = npc.shift(studio.map.time)
        let marked = studio.selectedCharacter == npc.id || studio.placingCharacter == npc.id
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 9) {
                VillagerSprite(look: npc.appearance)
                VStack(alignment: .leading, spacing: 3) {
                    Text(npc.name).fontWeight(.semibold)
                    if !npc.occupation.isEmpty { Text(npc.occupation).foregroundStyle(.secondary) }
                    if let shift, let location = studio.world.map(shift.mapID) {
                        Button(location.name) {
                            studio.switchMap(shift.mapID)
                            if location.time == shift.time { studio.selectedCharacter = npc.id }
                        }.buttonStyle(.link).help("Open map · \(shift.cell.x), \(shift.cell.y)")
                    } else {
                        Text(npc.schedule.isEmpty ? "Not placed" : "Off duty").foregroundStyle(.secondary)
                    }
                }.lineLimit(1).font(.callout)
                Spacer(minLength: 0)
                Menu {
                    Button("Duplicate") {
                        var clone = npc
                        clone.id = UUID()
                        clone.name += " copy"
                        clone.schedule = []
                        studio.characterDraft = clone
                    }
                    Button("Delete…", role: .destructive) { removing = npc }
                } label: { Image(systemName: "ellipsis") }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            }
            HStack {
                Button("Edit…") { studio.characterDraft = npc }
                Button(studio.placingCharacter == npc.id ? "Cancel" : "Place") {
                    if studio.placingCharacter == npc.id { studio.clearSelection() }
                    else { studio.beginPlacement(npc) }
                }
                Spacer()
                if npc.shopEnabled { Image(systemName: "basket").help("Merchant") }
            }.controlSize(.small)
        }
        .padding(10).background(Color.raised, in: RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(marked ? Color.jade : .clear))
        .disabled(!studio.canEdit(.characters))
        .onDrag { NSItemProvider(object: "character:\(npc.id)" as NSString) }
    }
}

struct CharacterInspector: View {
    @Bindable var studio: Studio
    let npc: JadeCharacter
    var body: some View {
        SectionTitle(studio.placingCharacter == nil ? "Character" : "Place character")
        HStack(spacing: 12) {
            VillagerSprite(look: npc.appearance, height: 80)
            VStack(alignment: .leading) {
                Text(npc.name).font(.headline)
                Text(npc.occupation).foregroundStyle(.secondary)
                Button("Edit character…") { studio.characterDraft = npc }
            }
        }
        if studio.placingCharacter != nil {
            Text("Click a walkable tile. Existing shifts for the selected times will move here. Esc to cancel.")
        } else {
            Text("Drag to move this shift. Other times are unchanged.")
            Button("Remove from \(studio.map.time.rawValue)") { studio.unplaceCharacter(npc.id) }
        }
        ForEach(JadeTime.allCases, id: \.self) { time in
            HStack {
                Image(systemName: time.symbol).frame(width: 18).help(time.rawValue)
                if let shift = npc.shift(time), let target = studio.world.map(shift.mapID) {
                    Text(target.name).lineLimit(1)
                    Spacer()
                    Text("\(shift.cell.x), \(shift.cell.y)").monospacedDigit()
                } else { Text("Off duty") }
            }.foregroundStyle(time == studio.map.time ? .primary : .secondary)
        }
    }
}
