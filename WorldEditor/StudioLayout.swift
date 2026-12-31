import SwiftUI

extension Color {
    static let jade = Color(white: 0.94)
    static let panel = Color(white: 0.125)
    static let raised = Color.white.opacity(0.056)
    static let ink = Color(white: 0.075)
}

struct StudioIcon: View {
    var symbol: String
    var tip: String
    var on: Bool
    var action: () -> Void
    @State private var hovering = false
    @Environment(\.isEnabled) private var enabled

    init(_ symbol: String, _ tip: String, on: Bool = false, action: @escaping () -> Void) {
        self.symbol = symbol
        self.tip = tip
        self.on = on
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(on ? Color.jade : .white.opacity(hovering ? 1 : 0.75))
                .frame(width: 30, height: 30)
                .background(on ? Color.jade.opacity(0.15) : hovering ? Color.raised : .clear, in: RoundedRectangle(cornerRadius: 7))
                .contentShape(Rectangle())
        }
        .opacity(enabled ? 1 : 0.36)
        .onHover { hovering = $0 }
        .buttonStyle(.plain).help(tip).accessibilityLabel(tip)
    }
}

struct SectionTitle: View {
    let label: String
    init(_ label: String) { self.label = label }
    var body: some View {
        Text(label.uppercased()).font(.system(size: 10, weight: .bold)).tracking(1.15)
            .foregroundStyle(.secondary)
    }
}

struct StudioLayout: View {
    @Bindable var studio: Studio
    @AppStorage("Jade.libraryWidth") private var left = 282.0
    @AppStorage("Jade.inspectorWidth") private var right = 284.0
    @AppStorage("Jade.tileHover") private var tileHover = false

    var body: some View {
        VStack(spacing: 0) {
            header.background(Color.panel).zIndex(2)
            Divider()
            ZStack {
                GeometryReader { geo in
                    let limit = min(460, (geo.size.width - 435) / 2)
                    HStack(spacing: 0) {
                        LibraryPanel(studio: studio)
                            .frame(width: min(limit, left))
                            .frame(maxHeight: .infinity, alignment: .top)
                            .background(Color.panel)
                            .clipped().zIndex(1)
                        PanelHandle(width: $left, range: 220...max(220, limit), direction: 1)
                        VStack(spacing: 0) {
                            CanvasHost(studio: studio)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .clipped()
                            Divider()
                            footer.background(Color.panel).zIndex(1)
                        }
                        .clipped()
                        PanelHandle(width: $right, range: 258...max(258, limit), direction: -1)
                        VSplitView {
                            Inspector(studio: studio)
                                .frame(minHeight: 245, idealHeight: 500, maxHeight: .infinity)
                            LayersPanel(studio: studio)
                                .frame(minHeight: 108, idealHeight: 310, maxHeight: 360)
                        }
                        .frame(width: min(limit, right))
                        .frame(maxHeight: .infinity)
                        .background(Color.panel)
                        .clipped().zIndex(1)
                    }
                }
                .opacity(studio.playing ? 0 : 1)
                .allowsHitTesting(!studio.playing)
                if let session = studio.playSession { preview(session) }
            }
        }
        .background(Color.panel)
        .sheet(item: $studio.sheet) { sheet in StudioDialog(studio: studio, kind: sheet) }
        .sheet(item: $studio.characterDraft, onDismiss: { studio.surface?.focus() }) { draft in
            CharacterEditor(studio: studio, character: draft)
        }
        .alert("Jade Studio", isPresented: Binding(get: { studio.error != nil }, set: { if !$0 { studio.error = nil } })) {
            Button("OK") { studio.error = nil }
        } message: { Text(studio.error ?? "") }
    }

    private var header: some View {
        HStack(spacing: 4) {
            Menu {
                Button("New Project…") { studio.sheet = .newProject }
                Button("Open…") { studio.open() }
                Button("Save As…") { studio.save(as: true) }
                Button("Reveal in Finder") {
                    if let url = studio.url { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                }.disabled(studio.url == nil)
            } label: {
                Label("JADE STUDIO", systemImage: "square.3.layers.3d")
                    .font(.system(size: 11, weight: .heavy)).tracking(1.2).foregroundStyle(Color.jade)
            }
            .menuStyle(.borderlessButton).fixedSize(horizontal: true, vertical: false)
            .disabled(studio.playing)
            .help(studio.world.name)
            Divider().padding(9)
            if !studio.playing {
                HStack(spacing: 2) {
                    ForEach(StudioTool.allCases, id: \.self) { tool in
                        StudioIcon(tool.icon, "\(tool.label)  ·  \(tool.key.uppercased())", on: studio.tool == tool) {
                            studio.use(tool)
                        }
                    }
                }
                Divider().padding(9)
                StudioIcon("arrow.uturn.backward", "Undo  ⌘Z") { studio.undo() }.disabled(studio.history.isEmpty)
                StudioIcon("arrow.uturn.forward", "Redo  ⇧⌘Z") { studio.undo(redo: true) }.disabled(studio.future.isEmpty)
                StudioIcon("square.and.arrow.down", "Save  ⌘S") { studio.save() }
                StudioIcon("person.2", "Characters", on: studio.libraryTab == 2) {
                    studio.libraryTab = 2
                    studio.use(.select)
                }
            } else {
                Text("PLAYTEST").font(.caption.weight(.bold)).tracking(1).foregroundStyle(Color.jade)
                Text("WASD / arrows · Walk     E · Talk     I · Inventory").foregroundStyle(.secondary).padding(.leading, 12)
            }
            Spacer(minLength: 3)
            if studio.playing && studio.viewport.size == nil {
                Toggle("Tile hover", isOn: $tileHover)
                    .toggleStyle(.checkbox)
                    .help("Faintly highlight the tile under the cursor")
            }
            HStack(spacing: 0) {
                ForEach(JadeTime.allCases, id: \.self) { time in
                    StudioIcon(time.symbol, time.rawValue, on: studio.drawingTime == time) {
                        if studio.playing { studio.previewClock?.jump(to: time) }
                        else {
                            studio.selectedCharacter = nil
                            studio.edit { $0.time = time }
                        }
                    }
                }
            }.background(Color.ink, in: RoundedRectangle(cornerRadius: 8))
            Menu {
                ForEach(StudioViewport.allCases, id: \.self) { viewport in
                    Button { studio.viewport = viewport } label: { Label(viewport.rawValue, systemImage: viewport.icon) }
                }
            } label: { Image(systemName: studio.viewport.icon).frame(width: 22) }
                .menuStyle(.borderlessButton).fixedSize().padding(.horizontal, 5).help("Playtest viewport")
            Button { studio.togglePlay() } label: {
                Label(studio.playing ? "Stop" : "Play", systemImage: studio.playing ? "stop.fill" : "play.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Color.ink).padding(.horizontal, 13).frame(height: 31)
                    .background(Color.jade, in: RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain).help("Playtest  ⌘R")
            if !studio.playing { StudioIcon("square.and.arrow.up", "Publish ready maps…  ⇧⌘P") { studio.publish() } }
        }
        .padding(.horizontal, 12).frame(height: 55)
    }

    private var footer: some View {
        HStack(spacing: 4) {
            StudioIcon("grid", "Grid  ⌘'", on: studio.showGrid) { studio.showGrid.toggle() }
            StudioIcon("dot.square", "Snap  ⌘;", on: studio.snap) { studio.snap.toggle() }
            Text(studio.map.name).fontWeight(.medium).lineLimit(1)
            Text("\(studio.map.columns)×\(studio.map.rows)").foregroundStyle(.secondary)
            Spacer(minLength: 2)
            Text(studio.status).font(.caption).lineLimit(1).foregroundStyle(.secondary)
                .help(studio.url?.path ?? "Save to choose a project file")
            StudioIcon("minus", "Zoom out") { studio.surface?.zoom(1/1.2) }
            Text("\(Int(studio.zoom * 100))%").monospacedDigit().frame(width: 41)
            StudioIcon("plus", "Zoom in") { studio.surface?.zoom(1.2) }
            StudioIcon("arrow.up.left.and.arrow.down.right", "Fit map  0") { studio.surface?.fit() }
        }.font(.caption).padding(.horizontal, 7).frame(height: 37)
    }

    private func preview(_ session: JadePlaySession) -> some View {
        GeometryReader { geo in
            let device = studio.viewport.size
            let size = device ?? geo.size
            let scale = device == nil ? 1 : min((geo.size.width-40)/size.width, (geo.size.height-40)/size.height)
            JadePlayView(world: studio.world, art: studio.art, start: studio.map,
                         clock: studio.previewClock, touch: device != nil,
                         previewInsets: studio.viewport.safeInsets, tileHover: tileHover && device == nil,
                         session: session)
                .environment(\.jadeSpeechProvider, { line in
                    try await VoiceAccount.shared.dialogue(line, cast: session.project.characters)
                })
                .id(ObjectIdentifier(session))
                .frame(width: size.width, height: size.height)
                .background(.black)
                .clipShape(RoundedRectangle(cornerRadius: device == nil ? 0 : 28))
                .overlay(RoundedRectangle(cornerRadius: device == nil ? 0 : 28)
                    .strokeBorder(.white.opacity(0.15), lineWidth: device == nil ? 0 : 2).allowsHitTesting(false))
                .scaleEffect(scale)
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .background(Color.ink)
        .onReceive(Timer.publish(every: 30, on: .main, in: .common).autoconnect()) { _ in
            if studio.error == nil { studio.saveProgress() }
        }
        .onExitCommand { studio.togglePlay() }
    }
}

private struct PanelHandle: View {
    @Binding var width: Double
    let range: ClosedRange<Double>
    let direction: Double
    @State private var start: Double?
    @State private var over = false

    var body: some View {
        Rectangle()
            .fill(over ? Color.jade : .black.opacity(0.5))
            .frame(width: 1)
            .padding(.horizontal, 3)
            .background(Color.panel)
            .zIndex(2)
            .contentShape(Rectangle())
            .onHover { value in
                over = value
                if value { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
            }
            .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global).onChanged { event in
                let initial = start ?? min(range.upperBound, width)
                start = initial
                width = min(range.upperBound, max(range.lowerBound, initial + event.translation.width * direction))
            }.onEnded { _ in start = nil })
    }
}
