import Combine
import CoreGraphics
import SwiftUI

/// Used unchanged by the iOS village and macOS playtest. Mobile preview scales
/// the entire view *after* layout, including its controls and camera calculation.
struct JadePlayView: View {
    @State private var session: JadePlaySession
    private var project: JadeWorld { session.project }
    private var home: JadeQuestMaps? { session.home }
    private var player: JadeWalker { session.player }
    private var bag: JadeBag { session.bag }
    private var clock: JadeClock { session.clock }
    private var world: JadeWorld { session.tour ?? project }
    let art: JadeArt
    var touch: Bool
    let previewInsets: EdgeInsets
    let tileHover: Bool
    @State private var cursor: CGPoint?
    @State private var routine: JadeRoutine
    @State private var travel = JadeTravelFade.idle
    @State private var terrain = JadeRenderer.TerrainCache()
    @State private var stick = CGPoint.zero
    @GestureState private var touchingStick = false
    @State private var keys: Set<KeyEquivalent> = []
    @State private var last: Date?
    @State private var journal: JadeJournal
    @State private var farmNotice: (message: String, until: TimeInterval)?
    @State private var panel: JadePlayPanel?
    @FocusState private var focused: Bool
    @Environment(\.scenePhase) private var phase
    private let ticks = Timer.publish(every: 1 / 60, on: .main, in: .common).autoconnect()

    init(world: JadeWorld, art: JadeArt, start: JadeMap, clock: JadeClock? = nil, touch: Bool = true,
         previewInsets: EdgeInsets = EdgeInsets(), journal: JadeJournal? = nil, tileHover: Bool = false,
         session: JadePlaySession? = nil) {
        let run = session ?? JadePlaySession(world: world, start: start, clock: clock)
        _session = State(initialValue: run)
        self.tileHover = tileHover && !touch
        _journal = State(initialValue: journal ?? JadeJournal())
        self.art = art
        self.touch = touch
        self.previewInsets = previewInsets
        _routine = State(initialValue: JadeRoutine(world, at: run.clock.period))
    }

    var body: some View {
        GeometryReader { geo in
            if let map = world.map(player.mapID) {
                let portrait = geo.size.width < geo.size.height && touch
                let safeHeight = geo.size.height - previewInsets.top - previewInsets.bottom
                let controlsHeight = min(230, max(170, safeHeight * 0.26))
                let plot = panel == nil ? player.plot(in: map) : nil
                let sky = clock.sky
                ZStack {
                    Color(white: 0.065)
                    Canvas { context, size in
                        let camera = JadeCamera(view: size, map: map, point: player.point, touch: touch)
                        context.withCGContext { cg in
                            cg.translateBy(x: camera.origin.x, y: camera.origin.y)
                            cg.scaleBy(x: camera.scale, y: camera.scale)
                            let people = residents(in: map.id)
                            JadeRenderer.draw(map, in: cg, art: art, seconds: seconds,
                                              time: sky.period, walker: player, cache: terrain,
                                              residents: people,
                                              field: bag.fields[map.id], daylight: sky)
                            if let name = bag.quest.nextSpeaker,
                               let person = people.first(where: { $0.character.questName == name }) {
                                JadeRenderer.questMarker(above: person.bounds, in: cg, seconds: seconds)
                            }
                            #if os(macOS)
                            if tileHover, panel == nil, !travel.active, let cursor {
                                let cell = JadeCell(at: CGPoint(x: (cursor.x - camera.origin.x) / camera.scale,
                                                                y: (cursor.y - camera.origin.y) / camera.scale))
                                if map.contains(cell) {
                                    cg.setFillColor(CGColor(gray: 1, alpha: 0.09))
                                    cg.fill(cell.rect)
                                    let width = 1.5 / camera.scale
                                    cg.setStrokeColor(CGColor(gray: 1, alpha: 0.36))
                                    cg.stroke(cell.rect.insetBy(dx: width / 2, dy: width / 2), width: width)
                                }
                            }
                            #endif
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { location in
                        focused = true
                        guard !journal.active, panel == nil, !travel.active else { return }
                        journal.selected = nil
                        let camera = JadeCamera(view: geo.size, map: map, point: player.point, touch: touch)
                        let point = CGPoint(x: (location.x - camera.origin.x) / camera.scale,
                                            y: (location.y - camera.origin.y) / camera.scale)
                        if let object = JadeRenderer.object(at: point, in: map, art: art, seconds: seconds),
                           object.material != nil || (map.id == home?.cottage.id && !object.interaction.isEmpty) {
                            look(object)
                        } else if map.id == home?.cottage.id, let name = map.damage(at: JadeCell(at: point)) {
                            inspect(name)
                        }
                    }
                    .overlay { if panel == nil { plotTargets(map) } }
                    #if os(macOS)
                    .onContinuousHover { event in
                        guard tileHover else { return }
                        switch event {
                        case .active(let point): cursor = point
                        case .ended: cursor = nil
                        }
                    }
                    .onChange(of: tileHover) { cursor = nil }
                    #endif
                    // Only the world and its tile hit targets extend under the notch and home indicator.
                    .ignoresSafeArea(.container)
                    // SwiftUI can update the outgoing view after close() clears
                    // the optional. Keep its encounter alive through dismissal.
                    if let panel {
                        conversationOverlay(panel)
                    } else {
                        controls(map, plot: plot, height: portrait ? controlsHeight : 156)
                            .padding(previewInsets)
                    }
                }
                .allowsHitTesting(!travel.active)
                .overlay {
                    if travel.active {
                        Color.black.opacity(travel.opacity).ignoresSafeArea(.container).accessibilityHidden(true)
                    }
                }
            }
        }
        .environment(journal)
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onAppear {
            if session.home == nil { session.connectCottage(art: art) }
            focused = true
        }
        .onChange(of: phase) { _, _ in stopMoving(); last = nil; clock.pause() }
        .onChange(of: focused) { _, value in if !value { stopMoving() } }
        .onChange(of: clock.period) { _, period in
            routine.change(to: period, in: project)
            session.visitors = session.visitors.filter { $0.value.character.shift(period) == nil }
            if let npc = panel?.npc, panel?.gift != true, npc.shift(period) == nil, player.mapID != home?.yard.id { close() }
            focused = true
        }
        .onKeyPress(phases: [.down, .up, .repeat], action: handleKey)
        .onReceive(ticks) { now in
            guard phase == .active else { return }
            #if os(macOS)
            let command = NSEvent.modifierFlags.contains(.command)
            if command != journal.command { journal.command = command }
            #endif
            clock.tick(at: ProcessInfo.processInfo.systemUptime)
            let dt = now.timeIntervalSince(last ?? now)
            last = now
            routine.advance(in: project, seconds: dt, player: player, talkingTo: panel?.npc?.id)
            guard panel == nil else { return }
            var direction = stick
            if keys.contains(.leftArrow) || keys.contains("a") { direction.x -= 1 }
            if keys.contains(.rightArrow) || keys.contains("d") { direction.x += 1 }
            if keys.contains(.upArrow) || keys.contains("w") { direction.y -= 1 }
            if keys.contains(.downArrow) || keys.contains("s") { direction.y += 1 }
            let people = residents(in: player.mapID)
            travel.update(&session.player, in: world, direction: direction, seconds: dt, time: clock.period,
                          residents: people)
            if session.tour != nil, !travel.active, project.map(player.mapID) != nil { session.tour = nil }
            if player.walking || travel.active { journal.selected = nil }
            if travel.active { clearTravelInput() }
        }
    }

    private func conversationOverlay(_ panel: JadePlayPanel) -> some View {
        ZStack(alignment: .top) {
            JadeConversationView(panel: panel, art: art, bag: $session.bag, back: back, close: close,
                                 visit: session.tour == nil ? { home in self.visit(home) } : nil,
                                 showShortcuts: !touch)
            if let word = journal.selected {
                JadeWordCard(word: word, journal: journal).padding(8)
            }
        }
        .padding(previewInsets)
    }

    private func clearTravelInput() {
        stick = .zero
        // Both ends of the cottage trail face south. A held key must not
        // immediately send the player back through the gate.
        guard case .leaving(let next, _) = travel, let home else { return }
        if (player.mapID == home.yard.id && next.mapID == project.start) ||
           (player.mapID == project.start && next.mapID == home.yard.id) {
            keys.remove(.downArrow)
            keys.remove("s")
        }
    }

    private var nearbyNPC: JadeCharacter? {
        player.nearbyCharacter(in: world, residents: residents(in: player.mapID))
    }

    private func residents(in id: UUID) -> [JadeResident] {
        let scheduled = routine.residents(in: id)
        if id == home?.yard.id { return scheduled + Array(session.visitors.values) }
        return scheduled
    }

    private func updateHome(_ maps: JadeQuestMaps) {
        session.home = maps
        for map in [maps.cottage, maps.yard] {
            if let i = project.maps.firstIndex(where: { $0.id == map.id }) { session.project.maps[i] = map }
            else { session.project.maps.append(map) }
        }
    }

    private var seconds: TimeInterval { (last ?? .now).timeIntervalSinceReferenceDate }

    // Use the canvas's actual size, before phone preview scaling. Native button
    // hit areas make individual reachable tiles selectable on both platforms.
    private func plotTargets(_ map: JadeMap) -> some View {
        let here = JadeCell(at: player.point)
        let cells = [here, JadeCell(here.x-1, here.y), JadeCell(here.x+1, here.y),
                     JadeCell(here.x, here.y-1), JadeCell(here.x, here.y+1)]
        return GeometryReader { geo in
            let camera = JadeCamera(view: geo.size, map: map, point: player.point, touch: touch)
            let side = CGFloat(jadeUnit) * camera.scale
            if journal.active {
                #if os(macOS)
                JadeMapLookup { location in
                    let point = CGPoint(x: (location.x - camera.origin.x) / camera.scale,
                                        y: (location.y - camera.origin.y) / camera.scale)
                    let object = JadeRenderer.object(at: point, in: map, art: art, seconds: seconds,
                                                     field: bag.fields[map.id])
                    journal.selected = object.flatMap { JadeWord($0, art: art) }
                    focused = true
                }
                .frame(width: geo.size.width, height: geo.size.height)
                #else
                EmptyView()
                #endif
            } else {
                ForEach(cells.filter { player.canTend($0, in: map) }, id: \.self) { cell in
                    Button { tend(cell, in: map) } label: {
                        Color.clear.frame(width: side, height: side).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .focusEffectDisabled()
                    .accessibilityLabel(bag.plant(in: map, at: cell)?.crop.produce.chinese ?? "耕地")
                    .position(x: camera.origin.x + cell.centre.x * camera.scale,
                              y: camera.origin.y + cell.centre.y * camera.scale)
                }
            }
        }
    }

    private func tend(_ cell: JadeCell, in map: JadeMap) {
        guard panel == nil, !travel.active else { return }
        journal.selected = nil
        focused = true
        if map.id == home?.yard.id && !bag.quest.gardening {
            farmNotice = ("先安顿下来再播种。", seconds + 2)
            return
        }
        if player.canTend(cell, in: map), bag.plant(in: map, at: cell) == nil, bag.selectedSeed == nil {
            open()
            return
        }
        let now = Date.timeIntervalSinceReferenceDate
        do {
            let result = try session.bag.tend(cell, in: map, player: player, art: art, now: now)
            farmNotice = (result, now + 1.6)
        } catch {
            farmNotice = (error.localizedDescription, now + 1.6)
        }
    }

    private func stopMoving() {
        keys.removeAll()
        stick = .zero
        session.player.walking = false
    }

    private func open(_ npc: JadeCharacter? = nil, book: Bool = false, quests: Bool = false, collectibles: Bool = false) {
        guard !travel.active else { return }
        stopMoving()
        journal.selected = nil
        farmNotice = nil
        panel = JadePlayPanel(npc: npc, encounter: npc.map { session.encounters.meet($0, at: clock.period) })
        panel?.book = book
        panel?.quests = quests
        panel?.collectibles = collectibles
        focused = true
    }

    private func visit(_ home: JadeRental) {
        guard session.tour == nil, let source = project.map(player.mapID) else { return }
        var landing = player
        // The walker may be standing on the very edge of furniture, so
        // choose a valid return cell rather than blindly centering the feet.
        let here = JadeCell(at: player.point)
        if !source.standable(here.centre) { landing.point = source.spawn.centre }
        let room = home.room(art: art, returningTo: landing, completed: home == bag.rental ? bag.completedJob : nil)
        var preview = project
        preview.maps.append(room)
        session.tour = preview
        close()
        travel = .leaving(JadeWalker(in: room), elapsed: 0)
    }

    private func close() {
        journal.selected = nil
        journal.touchLookup = false
        if panel?.gift == true {
            if var maps = home {
                maps.decorate(art: art)
                updateHome(maps)
            }
            let rewards = JadePlayPanel(npc: nil)
            rewards.rewards = true
            panel = rewards
        } else {
            panel = nil
        }
        last = nil
        focused = true
    }

    private func back() {
        journal.selected = nil
        panel?.receipt = nil
        if panel?.gift == true { close() }
        else if panel?.reading != nil { panel?.reading = nil }
        else if panel?.showingBooks == true { panel?.showingBooks = false }
        else if panel?.questDetail == true { panel?.questDetail = false }
        else if panel?.rentals == true { panel?.rentals = false; panel?.confirming = nil }
        else if panel?.shopping == true { panel?.shopping = false }
        else if panel?.story != nil { panel?.story = nil }
        else if panel?.topic != nil { panel?.topic = nil }
        else { close() }
    }

    private func inspect(_ name: String) {
        guard let key = bag.quest.observation(name) else {
            farmNotice = ("先找李明了解房子的情况。", seconds + 2)
            return
        }
        open()
        panel?.inspection = name
        panel?.observation = JadeQuestScript.line(key)
    }

    private func nearbyDamage(_ map: JadeMap) -> String? {
        guard map.id == home?.cottage.id else { return nil }
        let c = JadeCell(at: player.point)
        return [JadeCell(c.x, c.y-1), c].compactMap { map.damage(at: $0) }.first
    }

    private func look(_ object: JadeObject) {
        let name = object.interaction.components(separatedBy: " · ")[0]
        if player.mapID == home?.cottage.id, JadeQuest.problems[name] != nil {
            inspect(name)
            return
        }
        if let material = object.material, var map = project.map(player.mapID) {
            guard session.bag.pickUp(object, player: player, map: &map) else {
                farmNotice = ("再走近一点。", seconds + 1.5)
                return
            }
            if var maps = home, map.id == maps.yard.id {
                maps.yard = map
                updateHome(maps)
            } else if let i = project.maps.firstIndex(where: { $0.id == map.id }) {
                session.project.maps[i] = map
            }
            journal.selected = nil
            farmNotice = ("\(material) +1", seconds + 1.5)
            focused = true
            return
        }
        let word = !object.interaction.isEmpty && !object.interaction.contains("·")
            ? JadeWord(object.interaction, "") : JadeWord(object, art: art)
        journal.selected = journal.selected == word ? nil : word
        focused = true
    }

    private func furnish() {
        guard var maps = home, bag.quest.stage == .settle,
              !bag.quest.furnished, player.mapID == maps.cottage.id else { return }
        maps.furnish(new: bag.quest.plan == .new, art: art)
        farmNotice = ("椅子摆好了。", seconds + 2)
        session.bag.furnish()
        updateHome(maps)
        focused = true
    }

    private func handleKey(_ press: KeyPress) -> KeyPress.Result {
        let key = press.key
        guard press.phase == .up || press.modifiers.isDisjoint(with: [.command, .control, .option]) else {
            return .ignored
        }
        if [.leftArrow, .rightArrow, .upArrow, .downArrow, "a", "s", "w", "d"].contains(key) {
            if panel?.reading != nil, press.phase == .down, key == .leftArrow || key == .rightArrow {
                journal.selected = nil
                panel?.turnPage(key == .leftArrow ? -1 : 1)
                return .handled
            }
            // Ignore repeats from keys still held after dismissing a panel.
            if press.phase == .up { keys.remove(key) }
            if press.phase == .down, panel == nil { keys.insert(key) }
            return .handled
        }
        guard !travel.active else { return .handled }
        guard press.phase == .down else { return .ignored }
        switch key {
        case .escape where journal.selected != nil: journal.selected = nil
        case .escape where panel != nil: back()
        case .escape where bag.selectedSeed != nil: session.bag.select(nil)
        case "f" where panel == nil:
            guard let map = world.map(player.mapID), let cell = player.plot(in: map) else { return .ignored }
            tend(cell, in: map)
        case "i" where panel?.npc == nil:
            if panel == nil || panel?.book == true || panel?.quests == true || panel?.collectibles == true { open() } else { close() }
        case "c" where panel?.npc == nil:
            if panel?.collectibles == true { close() } else { open(collectibles: true) }
        case "q" where panel?.npc == nil:
            if panel?.quests == true { close() } else { open(quests: true) }
        case "p" where panel == nil && player.mapID == home?.cottage.id:
            furnish()
        case "j" where panel?.npc == nil:
            if panel?.book == true { close() } else { open(book: true) }
        case "l" where panel == nil:
            guard let map = world.map(player.mapID) else { return .ignored }
            if let object = player.nearby(in: map) { look(object) }
            else if let damage = nearbyDamage(map) { inspect(damage) }
        case "e", .space:
            guard panel == nil else { return .ignored }
            if let npc = nearbyNPC { open(npc) }
            else if let map = world.map(player.mapID), let object = player.nearby(in: map) { look(object) }
            else if let map = world.map(player.mapID), let damage = nearbyDamage(map) { inspect(damage) }
        default: return .ignored
        }
        return .handled
    }

    private func controls(_ map: JadeMap, plot: JadeCell?, height: CGFloat) -> some View {
        let object = player.nearby(in: map)
        let npc = nearbyNPC
        return VStack(spacing: 8) {
            JadeHUD(amount: bag.coins, clock: clock, location: map.name, touch: touch,
                    openInventory: { open() }, openJournal: { open(book: true) }, openQuests: { open(quests: true) },
                    openCollectibles: { open(collectibles: true) })
                .padding(.top, 8)
            if let word = journal.selected {
                JadeWordCard(word: word, journal: journal)
            } else if let notice = farmNotice, notice.until > seconds {
                PixelText(text: notice.message, scale: 1.5, truncates: true)
                    .padding(.horizontal, 14).frame(height: 38)
                    .background(JadePlaque())
            } else if let crop = bag.selectedSeed {
                Button { session.bag.select(nil); focused = true } label: {
                    HStack(spacing: 8) {
                        JadeItemIcon(item: crop.seed)
                        VStack(alignment: .leading, spacing: 1) {
                            PixelText(text: "\(crop.seed.chinese) ×\(bag.count(crop.seed))", scale: 1.5, gold: true)
                            if plot == nil { Text("面向耕地播种").font(.caption) }
                        }
                        if !touch { JadeKeycap(key: "Esc") }
                        JadeMark(kind: .close, size: 13.5)
                    }.padding(.horizontal, 12).frame(height: 50)
                        .background(JadePlaque())
                }.accessibilityHint("取消选择种子")
            }
            Spacer(minLength: 0)
            HStack {
                if touch { joystick }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 8) {
                    if map.id == home?.cottage.id, bag.quest.stage == .settle, !bag.quest.furnished {
                        Button { furnish() } label: {
                            actionLabel(.next, "摆放椅子", "Place chair", key: "P")
                        }.buttonStyle(actionStyle(.jade))
                    }
                    if let plot { farmButton(plot, in: map) }
                    if let object {
                        let pickup = object.material != nil
                        Button { look(object) } label: {
                            actionLabel(.look, pickup ? "捡起" : "查看", pickup ? "Pick up" : "Look", key: "L")
                        }
                        .buttonStyle(actionStyle(.walnut))
                    } else if let damage = nearbyDamage(map) {
                        Button { inspect(damage) } label: {
                            actionLabel(.look, "检查", "Inspect", key: "L")
                        }.buttonStyle(actionStyle(.walnut))
                    }
                    if let npc {
                        Button { open(npc) } label: {
                            actionLabel(.speech, "交谈", "Talk", key: "E")
                        }
                        .buttonStyle(actionStyle(.cinnabar))
                        .accessibilityLabel("与\(npc.name)交谈 · Talk to \(npc.name)")
                        .help("与\(npc.name)交谈 · Talk to \(npc.name) (E / Space)")
                    }
                }
            }
            .frame(minHeight: height)
        }
        .padding(.horizontal, touch ? 14 : 28)
        .buttonStyle(.plain)
        .foregroundStyle(JadePaper.parchment)
    }

    private func farmButton(_ cell: JadeCell, in map: JadeMap) -> some View {
        let plant = bag.plant(in: map, at: cell)
        let growing = (plant?.remaining(at: seconds) ?? 0) > 0
        let action: (String, String)
        if growing { action = ("生长中", "Growing") }
        else if plant != nil { action = ("收获", "Harvest") }
        else if bag.selectedSeed == nil { action = ("选择种子", "Choose seeds") }
        else { action = ("播种", "Plant") }
        return Button { tend(cell, in: map) } label: {
            actionLabel(.sprout, action.0, action.1, key: growing ? nil : "F")
        }
        .buttonStyle(actionStyle(growing ? .walnut : .jade))
        .disabled(growing)
    }

    private func actionLabel(_ icon: JadeMark.Kind, _ chinese: String, _ english: String, key: String?) -> some View {
        HStack(spacing: touch ? 5 : 9) {
            JadeMark(kind: icon)
            VStack(spacing: 5) {
                PixelText(text: chinese, scale: 2)
                PixelText(text: english, scale: 1.5)
            }
            if !touch, let key { JadeKeycap(key: key) }
        }
        .padding(.horizontal, touch ? 9 : 14)
        .frame(height: 52)
    }

    private func actionStyle(_ finish: JadeSurface.Finish) -> JadeActionStyle {
        JadeActionStyle(touch: touch, moving: touchingStick, finish: finish)
    }

    private var joystick: some View {
        ZStack {
            JadeFrost(shape: Circle(), active: touchingStick)
            JadeFrost(shape: Circle(), active: touchingStick, knob: true)
                .frame(width: 50, height: 50)
                .offset(x: stick.x * 36, y: stick.y * 36)
        }
        .frame(width: 128, height: 128)
        .contentShape(Circle())
        .gesture(DragGesture(minimumDistance: 0)
            .updating($touchingStick) { _, active, _ in active = true }
            .onChanged { value in
                guard panel == nil, !travel.active else { return }
                let x = value.location.x - 64, y = value.location.y - 64
                let length = max(36, hypot(x, y))
                stick = CGPoint(x: x / length, y: y / length)
            }
            .onEnded { _ in stick = .zero })
        .onChange(of: touchingStick) { _, active in if !active { stick = .zero } }
        .accessibilityLabel("移动")
    }
}

#if os(macOS)
/// Capture the click in canvas coordinates, even when Command is still down.
private struct JadeMapLookup: NSViewRepresentable {
    var inspect: (CGPoint) -> Void

    final class Target: NSView {
        var inspect: ((CGPoint) -> Void)?
        override var isFlipped: Bool { true }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) {
            inspect?(convert(event.locationInWindow, from: nil))
        }
    }

    func makeNSView(context: Context) -> Target { Target() }
    func updateNSView(_ view: Target, context: Context) { view.inspect = inspect }
}
#endif

/// Fade only the glass, leaving the underlying map and the hit area intact.
private struct JadeFrost<Shape: InsettableShape>: View {
    let shape: Shape
    let active: Bool
    var knob = false

    var body: some View {
        shape.fill(.ultraThinMaterial)
            .overlay(shape.fill(.white.opacity(knob ? 0.56 : 0.08)))
            .opacity(active ? 0.62 : knob ? 0.31 : 0.13)
            .overlay(shape.strokeBorder(.white.opacity(active ? 0.75 : 0.32), lineWidth: 1.5))
            .shadow(color: .black.opacity(active ? 0.26 : 0.12), radius: 2, y: 1)
            .animation(.easeOut(duration: active ? 0.1 : 0.32), value: active)
            .allowsHitTesting(false)
    }
}

private struct JadeActionStyle: ButtonStyle {
    let touch: Bool
    let moving: Bool
    let finish: JadeSurface.Finish

    func makeBody(configuration: Configuration) -> some View {
        let active = moving || configuration.isPressed
        if touch {
            configuration.label
                .foregroundStyle(.white)
                .shadow(color: .black, radius: 2, y: 1)
                .opacity(active ? 1 : 0.62)
                .animation(.easeOut(duration: 0.16), value: active)
                .background(JadeFrost(shape: Capsule(), active: active))
                .contentShape(Capsule())
        } else {
            configuration.label
                .padding(.bottom, 2)
                .background(JadeSurface(finish: finish, pressed: configuration.isPressed))
                .contentShape(Rectangle())
                .offset(y: configuration.isPressed ? 2 : 0)
        }
    }
}
