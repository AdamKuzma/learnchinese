import SwiftUI

struct ScheduleEditor: View {
    let studio: Studio
    @Binding var character: JadeCharacter
    @State private var time = JadeTime.midday
    @State private var browsing: UUID?
    @State private var message: String?
    @State private var route: [JadeCell]? = []
    @State private var cache = JadeRenderer.TerrainCache()

    private var shift: JadeShift? { character.shift(time) }
    private var target: JadeMap { studio.world.map(browsing ?? shift?.mapID ?? studio.active) ?? studio.map }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            ForEach(JadeTime.allCases, id: \.self) { period in
                let slot = character.shift(period)
                Button {
                    time = period
                    browsing = nil
                    message = nil
                } label: {
                    HStack {
                        Image(systemName: period.symbol).frame(width: 22)
                        Text(period.rawValue).frame(width: 115, alignment: .leading)
                        if let slot, let map = studio.world.map(slot.mapID) {
                            Text(map.name).lineLimit(1)
                            Spacer()
                            Text("\(slot.cell.x), \(slot.cell.y)").monospacedDigit()
                        } else {
                            Text("Off duty").foregroundStyle(.secondary)
                            Spacer()
                        }
                    }.padding(10).contentShape(Rectangle())
                        .background(time == period ? Color.white.opacity(0.15) : Color.raised, in: RoundedRectangle(cornerRadius: 8))
                }.buttonStyle(.plain)
            }
            HStack {
                Picker("Map", selection: Binding(get: { target.id }, set: { browsing = $0; message = nil })) {
                    ForEach(studio.world.maps) { map in
                        Text(map.name + (map.published ? "" : " · Draft")).tag(map.id)
                    }
                }
                Button("Off duty") {
                    character.schedule.removeAll { $0.time == time }
                    message = nil
                }.disabled(shift == nil)
            }
            Text("Click a tile for \(time.rawValue.lowercased()). Villagers walk between shifts using paths and connected entrances.")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Button("Copy to daylight") { if let shift { assign(shift.cell, times: ShiftScope.day.times) } }
                Button("Copy to all times") { if let shift { assign(shift.cell, times: JadeTime.allCases) } }
            }.disabled(shift?.mapID != target.id)
            if let message { Text(message).font(.callout).foregroundStyle(.orange) }
            if shift?.mapID == target.id {
                if route == nil {
                    Text("No walkable route from the previous shift. Check doorways, return links and blocked tiles.")
                        .font(.caption).foregroundStyle(.orange)
                } else if let route, route.count > 1 {
                    Text("Dots show the approach from the previous shift.").font(.caption).foregroundStyle(.secondary)
                }
            }
            placementMap(target)
        }
        .onChange(of: time, initial: true) { _, _ in updateRoute() }
        .onChange(of: character.schedule) { _, _ in updateRoute() }
    }

    private func updateRoute() {
        let periods = JadeTime.allCases
        let previous = periods[(periods.firstIndex(of: time)! + periods.count - 1) % periods.count]
        guard let start = character.shift(previous), let shift else { route = []; return }
        route = JadeRoutine.preview(from: start, to: shift, in: studio.world)
    }

    private func placementMap(_ map: JadeMap) -> some View {
        let tile = max(16, min(540 / CGFloat(map.columns), 284 / CGFloat(map.rows)))
        let w = tile * CGFloat(map.columns), h = tile * CGFloat(map.rows)
        let slot = shift.flatMap { $0.mapID == map.id ? $0 : nil }
        let residents = studio.world.residents(in: map, time: time).filter { $0.id != character.id }
        return ScrollView([.horizontal, .vertical]) {
            Canvas { context, _ in
                context.withCGContext { cg in
                    cg.scaleBy(x: tile/24, y: tile/24)
                    var scene = residents
                    if let slot { scene.append(JadeResident(character: character, cell: slot.cell)) }
                    JadeRenderer.draw(map, in: cg, art: studio.art, seconds: 0, time: time, cache: cache, residents: scene)
                    cg.setStrokeColor(JadeRenderer.color("000000", alpha: 0.20))
                    cg.setLineWidth(0.6 * 24/tile)
                    for x in 1..<map.columns {
                        cg.move(to: CGPoint(x: x*24, y: 0))
                        cg.addLine(to: CGPoint(x: x*24, y: map.rows*24))
                    }
                    for y in 1..<map.rows {
                        cg.move(to: CGPoint(x: 0, y: y*24))
                        cg.addLine(to: CGPoint(x: map.columns*24, y: y*24))
                    }
                    cg.strokePath()
                    if let slot {
                        for step in route?.dropLast() ?? [] {
                            let dot = step.rect.insetBy(dx: 8, dy: 8)
                            cg.setFillColor(JadeRenderer.color("221b1b", alpha: 0.8))
                            cg.fillEllipse(in: dot)
                            cg.setFillColor(JadeRenderer.color("fff3ce"))
                            cg.fillEllipse(in: dot.insetBy(dx: 1.5, dy: 1.5))
                        }
                        cg.setStrokeColor(JadeRenderer.color("ffffff"))
                        cg.stroke(slot.cell.rect, width: 2*24/tile)
                    }
                }
            }.frame(width: w, height: h).contentShape(Rectangle())
                .onTapGesture { p in assign(JadeCell(Int(p.x/tile), Int(p.y/tile)), times: [time]) }
        }.frame(width: min(554, w), height: min(h, 294)).frame(maxWidth: .infinity)
    }

    private func assign(_ cell: JadeCell, times: [JadeTime]) {
        let map = target
        for period in times {
            if let issue = studio.world.placementIssue(cell, in: map, at: period, excluding: character.id) {
                message = "\(period.rawValue): \(issue)"
                return
            }
        }
        for period in times { character.setShift(period, map: map, cell: cell) }
        message = nil
    }
}
