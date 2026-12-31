import SwiftData
import SwiftUI

struct WordMapView: View {
    private enum JournalMode: Identifiable {
        case write, read(MapJournalEntry)
        var id: String {
            switch self {
            case .write: "write"
            case .read: "read"
            }
        }
    }

    let map: WordMap
    @AppStorage("wordMap.showPinyin") private var showPinyin = false
    @AppStorage("wordMap.showEnglish") private var showEnglish = false
    @State private var entry: MapJournalEntry?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selected: WordMap.Word?
    @State private var journal: JournalMode?
    @State private var journalHeight = PresentationDetent.large
    @State private var revealed = false
    @State private var offset = CGSize.zero
    @State private var zoom: CGFloat = 1
    @State private var fitZoom: CGFloat = 1
    @State private var glide: MapGlide?
    @State private var tapGuard = MapTapGuard()
    @GestureState private var drag = CGSize.zero
    @GestureState private var pinch: MagnifyGesture.Value?

    init(map: WordMap, entry: MapJournalEntry? = nil) {
        self.map = map
        _entry = State(initialValue: entry)
    }

    private var scale: CGFloat { min(2.4, max(0.25, zoom * (pinch?.magnification ?? 1))) }

    private func origin(in size: CGSize, mapBounds: CGRect) -> CGPoint {
        let anchor = pinch?.startAnchor ?? .center
        let x = size.width * anchor.x, y = size.height * anchor.y
        // Pan around the center of the whole drawing, not the prompt.
        return CGPoint(x: x + (size.width / 2 + offset.width - x) * scale / zoom + drag.width - mapBounds.midX * scale,
                       y: y + (size.height / 2 + offset.height - y) * scale / zoom + drag.height - mapBounds.midY * scale)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            canvas.ignoresSafeArea(.container, edges: .vertical)
            controls
        }
        .foregroundStyle(MapInk.text)
        .background(MapInk.paper.ignoresSafeArea())
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .onDisappear { stopGlide() }
        .onChange(of: reduceMotion) { stopGlide() }
        .sheet(item: $selected) { MapWordSheet(word: $0) }
        .sheet(item: $journal) { mode in
            let saved: MapJournalEntry? = if case .read(let entry) = mode { entry } else { nil }
            MapJournalView(map: map, entry: saved) { entry = $0 }
                .presentationDetents([.medium, .large], selection: $journalHeight)
                .presentationDragIndicator(.visible)
        }
    }

    private var canvas: some View {
        GeometryReader { geo in
            let bubbles = WordMap.Bubbles(showPinyin: showPinyin, showEnglish: showEnglish)
            let bounds = bubbles.bounds(of: map)
            let center = origin(in: geo.size, mapBounds: bounds)
            let trail = selectedPath
            let drawing = ZStack {
                ForEach(map.nodes) { node in
                    let parent = map.nodes.first { $0.id == node.parent }.map { bubbles.frame(for: $0) }
                    MapBranch(parent: parent, child: bubbles.frame(for: node), bend: node.bend ?? 0, layout: map.layout ?? .radial)
                        .trim(from: 0, to: revealed ? 1 : 0)
                        .stroke(trail.contains(node.id) ? MapInk.accent : MapInk.thread,
                                style: StrokeStyle(lineWidth: node.depth == 1 ? 1.6 : 1.2, lineCap: .round))
                        .animation(.easeOut(duration: 0.16), value: selected?.id)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.23).delay(Double(node.depth - 1) * 0.07),
                                   value: revealed)
                        .scaleEffect(scale, anchor: .topLeading)
                        .offset(x: center.x, y: center.y)
                        .allowsHitTesting(false)
                }
                Text(map.prompt)
                    .font(.system(size: 18, weight: .medium))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, 10)
                    .padding(.top, 6)
                    .frame(width: WordMap.root.width, height: WordMap.root.height)
                    .mapSurface(RoundedRectangle(cornerRadius: 22))
                    .overlay(alignment: .top) {
                        MapMandarin().frame(width: 40, height: 40).offset(y: -30)
                    }
                    .scaleEffect(scale)
                    .position(center)
                ForEach(map.nodes) { node in
                    let frame = bubbles.frame(for: node)
                    wordButton(node, frame: frame, bubbles: bubbles)
                        .scaleEffect(scale)
                        .position(x: center.x + frame.midX * scale, y: center.y + frame.midY * scale)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            TimelineView(.animation(paused: glide == nil)) { frame in
                let elapsed = glide.map { frame.date.timeIntervalSince($0.start) } ?? 0
                drawing
                    .offset(glide?.travel(after: elapsed) ?? .zero)
                    .onChange(of: elapsed >= MapGlide.duration) { _, finished in
                        if finished { stopGlide() }
                    }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .simultaneousGesture(panAndZoom(in: geo.size))
            .onChange(of: overviewScale(in: geo.size, mapBounds: bounds), initial: true) { _, fit in
                fitZoom = fit
                if offset == .zero { zoom = fitZoom }
            }
            .onAppear {
                guard !revealed else { return }
                if let entry { journal = .read(entry) }
                revealed = true
            }
        }
    }

    private var controls: some View {
        HStack {
            Button {
                stopGlide()
                withAnimation(reduceMotion ? nil : .snappy) {
                    zoom = zoom == fitZoom && offset == .zero ? 1 : fitZoom
                    offset = .zero
                }
            } label: {
                Image(systemName: "viewfinder").frame(width: 32, height: 32)
            }
            .accessibilityLabel("Center map")
            Spacer()
            if let entry {
                Button {
                    stopGlide()
                    journal = .read(entry)
                } label: {
                    Image(systemName: "book").frame(width: 32, height: 32)
                }
                .accessibilityLabel("Read saved entry")
            }
            Button {
                stopGlide()
                journalHeight = .large
                journal = .write
            } label: {
                Label("Write", systemImage: "square.and.pencil")
                    .padding(.horizontal, 8)
                    .frame(height: 32)
            }
        }
        .buttonStyle(.glass)
        .padding()
    }

    private var selectedPath: Set<String> {
        var path = Set<String>()
        var current = selected?.id
        while let id = current, path.insert(id).inserted {
            current = map.nodes.first { $0.id == id }?.parent
        }
        return path
    }

    private func wordButton(_ node: WordMap.Node, frame: CGRect, bubbles: WordMap.Bubbles) -> some View {
        let active = selected?.id == node.id
        let shape = RoundedRectangle(cornerRadius: bubbles.hasDetails ? 23 : frame.height / 2)
        return VStack(spacing: 2) {
            Text(node.word.hanzi)
                .font(.system(size: 22, weight: node.depth == 1 ? .semibold : .regular))
                .foregroundStyle(MapInk.text)
                .minimumScaleFactor(0.55)
            if bubbles.showPinyin && !node.word.pinyin.isEmpty {
                Text(node.word.pinyin).font(.system(size: 17, weight: .medium))
            }
            if bubbles.showEnglish && !node.word.english.isEmpty {
                Text(node.word.english).font(.system(size: 17))
            }
        }
        .foregroundStyle(MapInk.secondary)
        .lineLimit(1)
        .minimumScaleFactor(0.68)
        .padding(.horizontal, 9)
        .frame(width: frame.width, height: frame.height)
        .mapSurface(shape)
        .overlay(shape.stroke(MapInk.accent.opacity(active ? 1 : 0), lineWidth: 2))
        .contentShape(shape)
        .onTapGesture {
            guard glide == nil, pinch == nil, tapGuard.acceptsTap() else { return }
            select(node.word)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { select(node.word) }
        .scaleEffect(active && !reduceMotion ? 1.05 : 1)
        .animation(reduceMotion ? nil : .spring(duration: 0.24, bounce: 0.14), value: active)
        .scaleEffect(revealed || reduceMotion ? 1 : 0.93)
        .opacity(revealed ? 1 : 0)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2).delay(Double(node.depth) * 0.07),
                   value: revealed)
    }

    private func select(_ word: WordMap.Word) {
        stopGlide()
        AppHaptics.lightTap()
        selected = word
    }

    private func panAndZoom(in size: CGSize) -> some Gesture {
        let pan = DragGesture(minimumDistance: 0)
            .onChanged { value in
                tapGuard.track(translation: value.translation, stoppedGlide: glide != nil)
                stopGlide()
            }
            .updating($drag) { value, state, _ in state = value.translation }
        let magnify = MagnifyGesture()
            .onChanged { _ in tapGuard.suppressTap() }
            .updating($pinch) { value, state, _ in state = value }
        return pan.simultaneously(with: magnify).onEnded { value in
            let translation = value.first?.translation ?? .zero
            if value.second != nil { tapGuard.suppressTap() }
            else { tapGuard.track(translation: translation) }
            let anchor = value.second?.startAnchor ?? .center
            let newZoom = min(2.4, max(0.25, zoom * (value.second?.magnification ?? 1)))
            let factor = newZoom / zoom
            offset = CGSize(
                width: offset.width * factor + size.width * (anchor.x - 0.5) * (1 - factor) + translation.width,
                height: offset.height * factor + size.height * (anchor.y - 0.5) * (1 - factor) + translation.height
            )
            zoom = newZoom
            if !reduceMotion, value.second == nil, let pan = value.first,
               hypot(translation.width, translation.height) > 6 {
                glide = MapGlide(velocity: pan.velocity)
            }
        }
    }

    private func stopGlide() {
        guard let glide else { return }
        let travel = glide.travel(after: Date.now.timeIntervalSince(glide.start))
        offset.width += travel.width
        offset.height += travel.height
        self.glide = nil
    }

    private func overviewScale(in size: CGSize, mapBounds: CGRect) -> CGFloat {
        let width = mapBounds.width + 32
        let height = mapBounds.height + 36
        return max(0.25, min(1, size.width / width, (size.height - 210) / height))
    }

}

/// Tap and pan recognizers can both succeed because the pill follows the finger.
/// Measure movement on the stationary canvas, independent of the current zoom.
struct MapTapGuard {
    private var blockedUntil = Date.distantPast

    mutating func track(translation: CGSize, stoppedGlide: Bool = false, now: Date = .now) {
        if stoppedGlide {
            // The touch that brakes the canvas belongs to the pan, not the word.
            blockedUntil = now.addingTimeInterval(0.35)
        } else if hypot(translation.width, translation.height) >= 4 {
            suppressTap(now: now)
        }
    }

    mutating func suppressTap(now: Date = .now) {
        blockedUntil = max(blockedUntil, now.addingTimeInterval(0.15))
    }

    func acceptsTap(now: Date = .now) -> Bool { now >= blockedUntil }
}

/// Cubic ease-out with the finger's release velocity as its initial slope.
/// Sample the same curve on interruption so the next drag starts where it landed.
struct MapGlide {
    static let duration: TimeInterval = 0.54
    let start = Date.now
    private let distance: CGSize

    init?(velocity: CGSize) {
        let speed = hypot(velocity.width, velocity.height)
        guard speed.isFinite, speed > 65 else { return nil }
        let factor = min(Self.duration / 3, 300 / speed)
        distance = CGSize(width: velocity.width * factor, height: velocity.height * factor)
    }

    func travel(after elapsed: TimeInterval) -> CGSize {
        let remaining = 1 - min(1, max(0, elapsed / Self.duration))
        let fraction = 1 - remaining * remaining * remaining
        return CGSize(width: distance.width * fraction, height: distance.height * fraction)
    }
}

private struct MapBranch: Shape {
    let parent: CGRect?
    let child: CGRect
    let bend: CGFloat
    let layout: WordMap.Layout

    func path(in rect: CGRect) -> Path {
        let source = parent ?? WordMap.root
        let dx = child.midX - source.midX
        let dy = child.midY - source.midY
        let gapX = abs(dx) - (source.width + child.width) / 2
        let gapY = abs(dy) - (source.height + child.height) / 2
        let horizontal = layout == .leftToRight || (layout == .radial && gapX > gapY)
        let start: CGPoint
        let end: CGPoint
        if horizontal {
            let port = layout == .leftToRight ? min(1, max(-1, dy / 240)) * 17 : 0
            start = CGPoint(x: dx > 0 ? source.maxX : source.minX, y: source.midY + port)
            end = CGPoint(x: dx > 0 ? child.minX : child.maxX, y: child.midY)
        } else {
            // Separate the four main stems around the fruit and title.
            let port: CGFloat
            if layout == .topToBottom {
                let limit: CGFloat = parent == nil ? 52 : 12
                port = min(limit, max(-limit, dx * 0.24))
            } else {
                port = parent == nil ? source.width * (dx > 0 ? 0.27 : -0.27) : 0
            }
            start = CGPoint(x: source.midX + port, y: dy > 0 ? source.maxY : source.minY)
            end = CGPoint(x: child.midX, y: dy > 0 ? child.minY : child.maxY)
        }
        var path = Path()
        path.move(to: start)
        let mid = CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2)
        if parent == nil && layout != .radial {
            // Fan out at the prompt, then approach each first word head-on.
            if horizontal {
                path.addCurve(to: end, control1: CGPoint(x: start.x + 22, y: start.y + dy * 0.32),
                              control2: CGPoint(x: end.x - 25, y: end.y))
            } else {
                path.addCurve(to: end, control1: CGPoint(x: start.x + dx * 0.24, y: start.y + 28),
                              control2: CGPoint(x: end.x, y: end.y - 32))
            }
        } else if layout == .topToBottom && abs(dx) > 24 {
            // Keep the longer stems in their own lane until they pass the
            // neighboring fork, then turn out toward the destination.
            let turn = start.y + (end.y - start.y) * (0.72 + bend * 0.22)
            path.addQuadCurve(to: end, control: CGPoint(x: start.x, y: turn))
        } else if bend != 0 {
            // Keep the control point between the facing edges, so the arc
            // can't hook back through either label on a short connection.
            let bow = bend * min(100, hypot(end.x - start.x, end.y - start.y))
            let control = horizontal ? CGPoint(x: mid.x, y: mid.y + bow) : CGPoint(x: mid.x + bow, y: mid.y)
            path.addQuadCurve(to: end, control: control)
        } else if horizontal {
            path.addCurve(to: end, control1: CGPoint(x: mid.x, y: start.y),
                          control2: CGPoint(x: mid.x, y: end.y))
        } else {
            path.addCurve(to: end, control1: CGPoint(x: start.x, y: mid.y),
                          control2: CGPoint(x: end.x, y: mid.y))
        }
        return path
    }
}

struct MapWordSheet: View {
    let word: WordMap.Word
    @Environment(\.modelContext) private var context
    @State private var examples: [MapExample] = []
    @State private var contentHeight: CGFloat = 185

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(spacing: 5) {
                    Text(word.hanzi).font(.largeTitle.weight(.medium))
                    Text(word.pinyin).font(.title3).foregroundStyle(MapInk.secondary)
                    Text(word.english).font(.headline)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                if !examples.isEmpty { Divider() }
                ForEach(examples, id: \.chinese) { example in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(emphasized(example.chinese)).font(.title3)
                        Text(example.english).font(.subheadline).foregroundStyle(MapInk.secondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .textSelection(.enabled)
            .padding(24)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .foregroundStyle(MapInk.text)
        .presentationBackground(MapInk.paper)
        .presentationDetents([.height(max(165, contentHeight)), .large])
        .presentationDragIndicator(.visible)
        .onAppear {
            examples = (try? MapExample.load(for: word.hanzi, in: context)) ?? []
        }
    }

    private func emphasized(_ sentence: String) -> AttributedString {
        var text = AttributedString(sentence)
        for key in HanziNormalizer.lookupKeys(for: word.hanzi).sorted(by: { $0.count > $1.count }) {
            if let range = text.range(of: key) {
                text[range].inlinePresentationIntent = .stronglyEmphasized
                break
            }
        }
        return text
    }
}
