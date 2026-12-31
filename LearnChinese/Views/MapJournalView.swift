import SwiftData
import SwiftUI

struct MapJournalView: View {
    let map: WordMap
    let entry: MapJournalEntry?
    let onSave: (MapJournalEntry) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var startedAt = Date.now
    @State private var text: String
    @State private var used: Set<String>
    @State private var selected: WordMap.Word?
    @State private var confirmingDiscard = false
    @State private var saveFailed = false

    init(map: WordMap, entry: MapJournalEntry?, onSave: @escaping (MapJournalEntry) -> Void) {
        self.map = map
        self.entry = entry
        self.onSave = onSave
        let initial = entry?.text ?? ""
        _text = State(initialValue: initial)
        let matches = MapWordMatcher(words: map.nodes.map(\.id)).matches(in: initial)
        _used = State(initialValue: Set(matches.map(\.word)))
    }

    private var isBlank: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        NavigationStack {
            VStack(spacing: 4) {
                VStack(alignment: .leading, spacing: 0) {
                    JournalHeading(date: entry?.date ?? startedAt, prompt: map.prompt)
                        .padding([.horizontal, .top], 20)
                    MapJournalEditor(text: $text, used: $used, map: map, editable: entry == nil)
                        .overlay(alignment: .topLeading) {
                            if text.isEmpty {
                                Text("Start writing…")
                                    .font(.title3)
                                    .foregroundStyle(MapInk.secondary.opacity(0.72))
                                    .padding(.leading, 20)
                                    .padding(.top, 14)
                                    .allowsHitTesting(false)
                                    .accessibilityHidden(true)
                            }
                        }
                }
                .journalCard()
                .padding(.horizontal, 16)
                .padding(.top, 10)
                wordStrip
            }
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity)
            .foregroundStyle(MapInk.text)
            .background(MapInk.paper.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        if entry == nil && !isBlank { confirmingDiscard = true }
                        else { dismiss() }
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("Close")
                    .confirmationDialog("Discard journal entry?", isPresented: $confirmingDiscard) {
                        Button("Discard", role: .destructive) { dismiss() }
                    }
                }
                if entry == nil {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save", action: save).disabled(isBlank)
                    }
                }
            }
        }
        .interactiveDismissDisabled(entry == nil && !isBlank)
        .sheet(item: $selected) { MapWordSheet(word: $0) }
        .alert("Couldn’t save entry", isPresented: $saveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your text is still here. Please try again.")
        }
    }

    private var wordStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(map.nodes) { node in
                    let matched = used.contains(node.id)
                    Button {
                        selected = node.word
                    } label: {
                        Text(node.word.hanzi)
                            .font(.body)
                            .padding(.horizontal, 17)
                            .frame(height: 36)
                            .background(matched ? MapInk.accent.opacity(0.10) : MapInk.surface, in: Capsule())
                            .overlay(Capsule().strokeBorder(matched ? MapInk.accent.opacity(0.24) : MapInk.text.opacity(0.08)))
                            .overlay(alignment: .topTrailing) {
                                if matched {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(MapInk.paper, MapInk.accent)
                                        .transition(.scale.combined(with: .opacity))
                                }
                            }
                            .animation(.easeOut(duration: 0.16), value: matched)
                            .frame(height: 44)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(MapPressStyle())
                    .accessibilityValue(matched ? "Used" : "")
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
    }

    private func save() {
        do {
            let saved = try MapJournalEntry(map: map, text: text)
            context.insert(saved)
            do { try context.save() }
            catch {
                context.delete(saved)
                throw error
            }
            AppHaptics.addedItem()
            onSave(saved)
            dismiss()
        } catch {
            saveFailed = true
        }
    }
}

struct MapJournalHistory: View {
    @Query(sort: \MapJournalEntry.date, order: .reverse) private var entries: [MapJournalEntry]

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                ForEach(entries) { entry in
                    NavigationLink {
                        if let map = entry.map {
                            WordMapView(map: map, entry: entry)
                        } else {
                            ScrollView { Text(entry.text).textSelection(.enabled).padding() }
                                .navigationTitle(entry.prompt)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            JournalHeading(date: entry.date, prompt: entry.prompt)
                            Text(entry.text.trimmingCharacters(in: .whitespacesAndNewlines))
                                .font(.body)
                                .lineSpacing(5)
                                .lineLimit(3)
                                .foregroundStyle(MapInk.text.opacity(0.8))
                        }
                        .multilineTextAlignment(.leading)
                        .padding(20)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .journalCard()
                        .contentShape(RoundedRectangle(cornerRadius: 24))
                    }
                    .buttonStyle(MapPressStyle())
                }
            }
            .frame(maxWidth: 588)
            .padding(16)
        }
        .overlay {
            if entries.isEmpty {
                VStack(spacing: 10) {
                    MapMandarin().frame(width: 64, height: 64)
                    Text("Your first page is waiting.")
                        .font(.title3.weight(.medium))
                    Text("Open a map and tap Write.")
                        .foregroundStyle(MapInk.secondary)
                }
                .multilineTextAlignment(.center)
                .padding(24)
            }
        }
        .foregroundStyle(MapInk.text)
        .background(MapInk.paper.ignoresSafeArea())
        .navigationTitle("My journal")
        .navigationBarTitleDisplayMode(.large)
    }
}

private extension View {
    func journalCard() -> some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return clipShape(shape)
            .background {
                shape.fill(MapInk.surface)
                    .shadow(color: .black.opacity(0.04), radius: 8, y: 4)
            }
            .overlay(shape.strokeBorder(MapInk.text.opacity(0.055)))
    }
}

private struct JournalHeading: View {
    let date: Date
    let prompt: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                JournalStamp(date: date)
                    .frame(width: 36, height: 36)
                ViewThatFits(in: .horizontal) {
                    HStack {
                        day
                        Spacer()
                        time
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: 2) {
                        day
                        time
                    }
                }
                .font(.subheadline)
                .foregroundStyle(MapInk.secondary)
            }
            Text(prompt)
                .font(.title2.weight(.semibold))
                .lineLimit(2)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var day: some View {
        Text(date, format: .dateTime.month(.abbreviated).day().year())
            .fontWeight(.medium)
    }

    private var time: some View {
        Text(date, style: .time)
    }
}

/// A small local-time landscape, like a stamp on a journal page.
private struct JournalStamp: View {
    let date: Date

    var body: some View {
        let hour = Calendar.current.component(.hour, from: date)
        let night = hour < 5 || hour >= 20
        let twilight = hour < 9 || hour >= 17
        let sky: [Color] = night ? [Color(red: 0.16, green: 0.21, blue: 0.39), .indigo.opacity(0.55)]
            : twilight ? [Color(red: 0.99, green: 0.64, blue: 0.48), Color(red: 1, green: 0.88, blue: 0.63)]
            : [Color(red: 0.56, green: 0.78, blue: 0.9), Color(red: 0.92, green: 0.94, blue: 0.84)]
        Canvas { context, size in
            context.scaleBy(x: size.width / 36, y: size.height / 36)
            context.fill(Path(CGRect(x: 0, y: 0, width: 36, height: 36)),
                         with: .linearGradient(Gradient(colors: sky), startPoint: .zero, endPoint: CGPoint(x: 0, y: 29)))
            let sun = CGRect(x: hour < 12 ? 8 : 19, y: twilight && !night ? 14 : 7, width: 9, height: 9)
            context.fill(Path(ellipseIn: sun), with: .color(night || twilight ? .white : .yellow))
            if night {
                for point in [CGPoint(x: 6, y: 14), CGPoint(x: 16, y: 5), CGPoint(x: 29, y: 18)] {
                    context.fill(Path(ellipseIn: CGRect(origin: point, size: CGSize(width: 1.5, height: 1.5))), with: .color(.white))
                }
            }
            var hills = Path()
            hills.move(to: CGPoint(x: 0, y: 18))
            hills.addCurve(to: CGPoint(x: 36, y: 24), control1: CGPoint(x: 14, y: 15), control2: CGPoint(x: 20, y: 31))
            hills.addLine(to: CGPoint(x: 36, y: 36))
            hills.addLine(to: CGPoint(x: 0, y: 36))
            hills.closeSubpath()
            let ink = night ? Color(red: 0.10, green: 0.14, blue: 0.29)
                : twilight ? Color(red: 0.65, green: 0.31, blue: 0.22) : Color(red: 0.18, green: 0.42, blue: 0.33)
            context.fill(hills, with: .color(ink.opacity(0.48)))
            context.translateBy(x: 36, y: 2)
            context.scaleBy(x: -1, y: 1)
            context.fill(hills, with: .color(ink))
        }
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}
