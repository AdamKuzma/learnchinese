import SwiftUI

/// The small inspector preview and the enlarged picker use identical hit
/// testing and anchoring. The outline is the whole landing area, not a spawn.
struct ArrivalMap: View {
    let art: JadeArt
    let gate: JadeGate
    let target: JadeMap
    var detailed = false
    var choose: (JadeCell) -> Void
    @State private var cache = JadeRenderer.TerrainCache()

    var body: some View {
        GeometryReader { proxy in
            let tile = proxy.size.width / CGFloat(target.columns)
            let width = tile * CGFloat(gate.arrivalColumns), height = tile * CGFloat(gate.arrivalRows)
            let x = tile * CGFloat(gate.arrival.x), y = tile * CGFloat(gate.arrival.y)
            Canvas { context, size in
                context.withCGContext { cg in
                    let zoom = tile / CGFloat(jadeUnit)
                    cg.scaleBy(x: zoom, y: zoom)
                    JadeRenderer.draw(target, in: cg, art: art, seconds: 0, time: .midday, cache: cache)
                    cg.setStrokeColor(JadeRenderer.color("ffbd73"))
                    for other in target.gates where other.id != gate.returnID {
                        cg.stroke(other.rect, width: 2 / zoom)
                    }
                }
                if detailed {
                    var grid = Path()
                    for col in 1..<target.columns {
                        let px = CGFloat(col) * tile
                        grid.move(to: CGPoint(x: px, y: 0))
                        grid.addLine(to: CGPoint(x: px, y: size.height))
                    }
                    for row in 1..<target.rows {
                        let py = CGFloat(row) * tile
                        grid.move(to: CGPoint(x: 0, y: py))
                        grid.addLine(to: CGPoint(x: size.width, y: py))
                    }
                    context.stroke(grid, with: .color(.black.opacity(0.24)), lineWidth: 0.75)
                }
                let count = gate.arrivalColumns * gate.arrivalRows
                let rect = CGRect(x: x, y: y, width: width, height: height)
                context.fill(Path(rect), with: .color(.black.opacity(0.67)))
                context.stroke(Path(rect), with: .color(.black.opacity(0.74)), lineWidth: 3.5)
                context.stroke(Path(rect), with: .color(.white), lineWidth: 1.6)
                if (2...64).contains(count) {
                    for i in 0..<count {
                        let cell = CGRect(x: x + CGFloat(i % gate.arrivalColumns) * tile,
                                          y: y + CGFloat(i / gate.arrivalColumns) * tile, width: tile, height: tile)
                        context.stroke(Path(cell), with: .color(.white.opacity(0.7)), lineWidth: 0.8)
                        if tile >= 13 {
                            let label = Text("\(i+1)").font(.system(size: min(14, tile * 0.57), weight: .bold))
                                .foregroundColor(.white)
                            context.draw(label, at: CGPoint(x: cell.midX, y: cell.midY))
                        }
                    }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { p in
                let cell = JadeCell(Int(p.x / tile), Int(p.y / tile))
                if target.contains(cell) { choose(gate.clamped(cell, in: target)) }
            }
            Color.clear.frame(width: width, height: height)
                .allowsHitTesting(false).id("landing")
                .position(x: x + width/2, y: y + height/2)
        }
    }
}

struct ArrivalPicker: View {
    let studio: Studio
    let gate: JadeGate
    let target: JadeMap
    @State private var selection: JadeCell?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let draft = preview
        let tile = max(20, min(680 / CGFloat(target.columns), 430 / CGFloat(target.rows)))
        let w = tile * CGFloat(target.columns), h = tile * CGFloat(target.rows)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(target.name).font(.headline)
                Spacer()
                Text("X \(draft.arrival.x)   Y \(draft.arrival.y)").monospacedDigit()
            }
            Text("Click the top-left arrival tile. Other travel zones are outlined in amber.")
                .font(.caption).foregroundStyle(.secondary)
            ScrollViewReader { scroll in
                ScrollView([.horizontal, .vertical]) {
                    ArrivalMap(art: studio.art, gate: draft, target: target, detailed: true) { selection = $0 }
                        .frame(width: w, height: h)
                }
                .frame(width: min(w, 680), height: min(h, 430))
                .frame(maxWidth: .infinity)
                .onAppear { scroll.scrollTo("landing", anchor: .center) }
            }
            HStack {
                if let issue = draft.obstruction(from: studio.map, to: target) {
                    Text(issue).foregroundStyle(.orange)
                }
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button {
                    dismiss()
                    studio.editGate { $0.arrival = draft.arrival }
                } label: {
                    Text("Set arrival").fontWeight(.semibold).foregroundStyle(Color.ink)
                        .padding(.horizontal, 12).frame(height: 26)
                        .background(Color.jade, in: RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain).keyboardShortcut(.defaultAction)
            }
        }
        .frame(width: max(420, min(w, 680))).padding(16)
    }

    private var preview: JadeGate {
        var result = gate
        result.arrival = selection ?? gate.arrival
        return result
    }
}
