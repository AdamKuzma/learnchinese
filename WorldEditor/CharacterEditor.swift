import SwiftUI

/// A sheet owns an isolated draft. Apply is one ordinary world edit; cancel
/// discards even partially authored dialogue branches and shift changes.
struct CharacterEditor: View {
    let studio: Studio
    @State private var character: JadeCharacter
    @State private var facing = "down"
    @State private var walking = false
    @State private var page: Page
    @State private var issue: String?
    @Environment(\.dismiss) private var dismiss

    enum Page: String, CaseIterable {
        case profile = "Profile", appearance = "Appearance", voice = "Voice"
        case dialogue = "Dialogue", shop = "Shop", schedule = "Schedule"
        var icon: String {
            switch self {
            case .profile: "person.text.rectangle"
            case .appearance: "tshirt"
            case .voice: "waveform"
            case .dialogue: "bubble.left.and.bubble.right"
            case .shop: "basket"
            case .schedule: "calendar.badge.clock"
            }
        }
    }

    init(studio: Studio, character: JadeCharacter, page: Page = .profile) {
        self.studio = studio
        _character = State(initialValue: character)
        _page = State(initialValue: page)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                sidebar.frame(width: 218).background(Color.ink)
                Divider()
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text(page.rawValue).font(.title2.bold())
                        Spacer()
                        SectionTitle("Character editor")
                    }.padding(22)
                    Divider()
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            switch page {
                            case .profile: profile
                            case .appearance: AppearanceEditor(appearance: $character.appearance)
                            case .voice:
                                CharacterVoice(voiceID: $character.voiceID, speed: $character.speed,
                                               greeting: character.greetings.first?.text ?? "你好！",
                                               automaticVoice: VoiceAccount.shared.automaticVoice(for: character, in: studio.world.characters),
                                               replacement: VoiceAccount.shared.replacement(for: character, in: studio.world.characters))
                            case .dialogue: DialogueEditor(character: $character)
                            case .shop: ShopEditor(character: $character)
                            case .schedule: ScheduleEditor(studio: studio, character: $character)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(22)
                    }.id(page)
                }.frame(width: 620)
            }
            Divider()
            HStack(spacing: 12) {
                if let issue {
                    Text(issue).font(.caption).foregroundStyle(.orange).lineLimit(2)
                } else {
                    Text("Changes apply to every shift.").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save & Place") { commit(place: true) }
                Button { commit(place: false) } label: {
                    Text("Save Character").fontWeight(.semibold).foregroundStyle(Color.ink)
                        .padding(.horizontal, 14).frame(height: 30)
                        .background(Color.jade, in: RoundedRectangle(cornerRadius: 7))
                }.buttonStyle(.plain).keyboardShortcut("s")
            }.padding(.horizontal, 18).frame(height: 60)
        }
        .frame(width: 839, height: min(680, (NSScreen.main?.visibleFrame.height ?? 800) - 80))
        .background(Color.panel)
        .preferredColorScheme(.dark)
        .interactiveDismissDisabled()
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 5) {
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 14)
                    .fill(RadialGradient(colors: [Color(white: 0.30), Color(white: 0.145)],
                                         center: .center, startRadius: 8, endRadius: 126))
                Ellipse().fill(.black.opacity(0.38)).frame(width: 81, height: 14).padding(.bottom, 14)
                TimelineView(.animation(minimumInterval: 0.12, paused: !walking)) { tick in
                    let frame = walking ? Int(tick.date.timeIntervalSinceReferenceDate / 0.12) % 4 : -1
                    Image(decorative: character.appearance.sprite(facing: facing, frame: frame), scale: 1)
                        .resizable().interpolation(.none).frame(width: 104, height: 160)
                }.frame(width: 104, height: 160).padding(.bottom, 20)
            }.frame(height: 196)
            HStack {
                Picker("Facing", selection: $facing) {
                    ForEach(["left", "up", "down", "right"], id: \.self) { direction in
                        Image(systemName: "arrow." + direction).tag(direction).help(direction.capitalized)
                    }
                }.labelsHidden().pickerStyle(.segmented)
                Button { walking.toggle() } label: {
                    Image(systemName: walking ? "pause.fill" : "figure.walk")
                }.help(walking ? "Pause walk" : "Preview walk")
            }
            Text(character.name.isEmpty ? "New character" : character.name).font(.title3.bold())
                .padding(.top, 7).lineLimit(1)
            Text(character.occupation.isEmpty ? "Villager" : character.occupation)
                .font(.callout).foregroundStyle(.secondary).lineLimit(1)
            Divider().padding(.vertical, 10)
            ForEach(Page.allCases, id: \.self) { option in
                Button { page = option } label: {
                    HStack(spacing: 10) {
                        Image(systemName: option.icon).frame(width: 20)
                        Text(option.rawValue)
                        Spacer()
                        if option == .shop && character.shopEnabled { Image(systemName: "checkmark") }
                    }
                    .padding(.horizontal, 12).frame(height: 34).contentShape(Rectangle())
                    .background(page == option ? Color.white.opacity(0.13) : .clear, in: RoundedRectangle(cornerRadius: 7))
                }.buttonStyle(.plain).foregroundStyle(page == option ? .primary : .secondary)
            }
            Spacer(minLength: 0)
        }.padding(16)
    }

    private var profile: some View {
        VStack(alignment: .leading, spacing: 15) {
            SectionTitle("Identity")
            HStack(alignment: .bottom, spacing: 18) {
                VStack(alignment: .leading) {
                    Text("Name")
                    TextField("Character name", text: $character.name)
                }
                VStack(alignment: .leading) {
                    Text("Age")
                    HStack {
                        TextField("Age", value: $character.age, format: .number).frame(width: 58)
                        Stepper("Age", value: $character.age, in: 0...120).labelsHidden()
                    }
                }
            }
            Text("Occupation")
            TextField("Tea house keeper, farmer, teacher…", text: $character.occupation)
            Text("Personality")
            TextField("Traits, interests and speaking style", text: $character.personality, axis: .vertical)
                .lineLimit(4...8)
            Divider().padding(.vertical, 6)
            SectionTitle("In your world")
            HStack(spacing: 20) {
                Label("\(character.greetings.count) greetings", systemImage: "quote.bubble")
                Label("\(character.dialogue.count) exchanges", systemImage: "text.bubble")
                Label("\(character.schedule.count) shifts", systemImage: "clock")
            }.foregroundStyle(.secondary)
            Text("Set locations in Schedule, or use Save & Place to pick a tile on the current map.")
                .foregroundStyle(.secondary).font(.callout)
        }.textFieldStyle(.roundedBorder).controlSize(.large)
    }

    private func commit(place: Bool) {
        do {
            character.name = character.name.trimmingCharacters(in: .whitespacesAndNewlines)
            try studio.saveCharacter(character)
            if place {
                studio.beginPlacement(character)
            }
            dismiss()
        } catch { issue = error.localizedDescription }
    }
}

private struct DialogueEditor: View {
    @Binding var character: JadeCharacter
    @State private var showHints = true

    private func phrase(_ title: String, _ line: Binding<JadeLine>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            TextField(title, text: line.text, axis: .vertical)
            if showHints {
                TextField("Pinyin · automatic if blank", text: line.pinyin, axis: .vertical)
                TextField("English translation · optional", text: line.english, axis: .vertical)
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionTitle("Greetings")
                Spacer()
                Toggle("Edit pinyin and English", isOn: $showHints).controlSize(.small)
            }
            ForEach($character.greetings) { $greeting in
                HStack(alignment: .top) {
                    Picker("When", selection: Binding(get: {
                        greeting.firstMeeting == true ? "First meeting" : greeting.period?.rawValue ?? "Repeat"
                    }, set: { value in
                        greeting.firstMeeting = value == "First meeting" ? true : nil
                        greeting.period = JadeTime(rawValue: value)
                    })) {
                        Text("Repeat").tag("Repeat")
                        Text("First meeting").tag("First meeting")
                        ForEach(JadeTime.allCases, id: \.self) { Text($0.rawValue).tag($0.rawValue) }
                    }.labelsHidden().frame(width: 130)
                    phrase("Opening line", $greeting)
                    StudioIcon("minus.circle", "Remove greeting") {
                        let id = greeting.id
                        character.greetings.removeAll { $0.id == id }
                    }.disabled(character.greetings.count == 1)
                }
            }
            Button("Add greeting") { character.greetings.append(JadeLine()) }
            Divider()
            SectionTitle("Conversation")
            Text("Start with a player question and a reply. Add follow-ups to unlock more choices after that reply.")
                .font(.callout).foregroundStyle(.secondary)
            ForEach($character.dialogue) { $line in
                VStack(alignment: .leading, spacing: 9) {
                    if let job = line.homeJob {
                        Label(line.parentID == nil ? "Rental · \(job.rawValue) available" :
                                "Confirm \(job.rawValue) · charges \(job.price) gold",
                              systemImage: "house")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if let parent = character.dialogue.first(where: { $0.id == line.parentID }) {
                        Label("After: \(parent.question.text)", systemImage: "arrow.turn.down.right")
                            .font(.caption).lineLimit(1).foregroundStyle(.secondary)
                    } else {
                        Picker("Topic", selection: $line.kind) {
                            Text("Always available").tag(JadeExchange.Kind?.none)
                            ForEach(JadeExchange.Kind.allCases, id: \.self) { Text($0.rawValue).tag(Optional($0)) }
                        }
                    }
                    LabeledContent("Player") { phrase("What you say", $line.question) }
                    LabeledContent("Reply") { phrase("What the character says", $line.answer) }
                    HStack {
                        Button("Add follow-up") {
                            character.dialogue.append(JadeExchange(parentID: line.id))
                        }
                        Spacer()
                        Button("Remove branch", role: .destructive) { character.removeBranch(line.id) }
                    }.controlSize(.small)
                }.padding(12).background(Color.raised, in: RoundedRectangle(cornerRadius: 9))
            }
            Button("Add starting question") { character.dialogue.append(JadeExchange()) }
        }.textFieldStyle(.roundedBorder)
    }
}

private struct ShopEditor: View {
    @Binding var character: JadeCharacter
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Toggle("This character runs a shop", isOn: $character.shopEnabled).toggleStyle(.switch)
            Toggle("Offers home tours and rentals", isOn: Binding(get: { character.showsRentals == true },
                set: { character.showsRentals = $0 ? true : nil }))
            Menu("Add item") {
                ForEach(JadeItem.allCases.filter { item in !character.offers.contains { $0.item == item } }, id: \.self) { item in
                    Button(item.name) { character.offers.append(item.offer) }
                }
            }.fixedSize()
            Text("Set what this merchant sells to you and buys from you. Playtest purchases and sales carry over between sessions. Selling to the merchant replenishes their stock.")
                .foregroundStyle(.secondary).font(.callout)
            ForEach($character.offers) { $offer in
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        JadeItemIcon(item: offer.item)
                        Text(offer.item.name).font(.headline)
                        Text(offer.item.chinese).foregroundStyle(.secondary)
                        Spacer()
                    }
                    HStack {
                        Toggle("Sells for", isOn: $offer.sells).frame(width: 90, alignment: .leading)
                        number($offer.price).disabled(!offer.sells)
                        Text("Stock")
                        number($offer.stock).disabled(offer.unlimited || !offer.sells)
                        Toggle("Unlimited", isOn: $offer.unlimited).disabled(!offer.sells)
                    }
                    HStack {
                        Toggle("Buys for", isOn: $offer.buys).frame(width: 90, alignment: .leading)
                        number($offer.payout).disabled(!offer.buys)
                        Toggle("Limit", isOn: Binding(get: { offer.buyLimit != nil },
                                                       set: { offer.buyLimit = $0 ? 10 : nil })).disabled(!offer.buys)
                        if offer.buyLimit != nil {
                            number(Binding(get: { offer.buyLimit ?? 10 }, set: { offer.buyLimit = $0 }))
                                .disabled(!offer.buys)
                        }
                        if offer.sells && offer.buys && offer.payout > offer.price {
                            Text("Pays more than it charges").foregroundStyle(.orange).font(.caption)
                        }
                    }
                }.padding(13).background(Color.raised, in: RoundedRectangle(cornerRadius: 9))
                    .disabled(!character.shopEnabled)
            }
        }
    }

    private func number(_ binding: Binding<Int>) -> some View {
        TextField("0", value: binding, format: .number.grouping(.never))
            .textFieldStyle(.roundedBorder).monospacedDigit().frame(width: 66)
    }
}
