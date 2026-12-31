import CoreGraphics
import SwiftUI

/// The same stepped joinery at panel, item-slot and button sizes.
struct JadeSurface: View {
    enum Finish {
        case parchment, hardwood, well, paper, jade, cinnabar, walnut
    }

    let finish: Finish
    var pressed = false

    var body: some View {
        Canvas { context, size in
            context.withCGContext { cg in
                cg.setShouldAntialias(false)
                let w = size.width, h = size.height
                func paint(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ hex: String) {
                    guard width > 0, height > 0 else { return }
                    cg.setFillColor(JadeRenderer.color(hex))
                    cg.fill(CGRect(x: x, y: y, width: width, height: height))
                }
                func step(_ inset: CGFloat, _ cut: CGFloat, _ hex: String, lift: CGFloat = 0) {
                    let width = w - inset * 2, height = h - inset * 2 - lift
                    paint(inset + cut, inset, width - 2 * cut, height, hex)
                    paint(inset, inset + cut, width, height - 2 * cut, hex)
                    paint(inset + cut/2, inset + cut/2, width - cut, height - cut, hex)
                }
                func raised(_ lip: String, _ highlight: String, _ face: String, _ bevel: String, _ foot: String) {
                    step(0, 6, lip)
                    step(2, 4, foot)
                    step(2, 4, bevel, lift: 2)
                    step(2, 4, highlight, lift: 5)
                    step(4, 2, face, lift: 3)
                    paint(7, 2, 8, 2, finish == .paper ? "fffce0" : "ffe297")
                    paint(w - 10, h - 8, 4, 1, bevel)
                    if pressed {
                        cg.setAlpha(0.16)
                        step(0, 6, "301a23")
                    }
                }
                switch finish {
                case .parchment:
                    step(0, 10, "301a23")
                    step(2, 8, "713025", lift: 2)
                    step(3, 8, "e38b42", lift: 4)
                    step(5, 6, "9c492a", lift: 2)
                    step(7, 4, "ffcd6d", lift: 1)
                    step(8, 4, "60282a")
                    step(10, 4, "d49655")
                    step(12, 2, "ffedbd")
                    // Broken paper fibres, fixed in place when a list scrolls.
                    for row in stride(from: 16, to: Int(h) - 16, by: 9) {
                        for col in stride(from: 16 + (row * 31 % 53), to: Int(w) - 24, by: 67) {
                            paint(CGFloat(col), CGFloat(row), CGFloat(2 + row % 6), 1, "f7e2ae")
                        }
                    }
                    // Brass corner caps with a square jade pin.
                    for x in [CGFloat(5), w - 17] {
                        for y in [CGFloat(5), h - 17] {
                            paint(x, y, 12, 12, "6f3026")
                            paint(x+1, y+1, 10, 10, "ffc660")
                            paint(x+3, y+3, 6, 6, "643129")
                            paint(x+4, y+4, 4, 4, "32896b")
                            paint(x+4, y+4, 2, 2, "b9ef9c")
                        }
                    }
                case .hardwood:
                    step(0, 6, "673024")
                    step(2, 4, "bc6d39")
                    step(3, 4, "502328")
                    step(5, 2, "62312a")
                    for row in stride(from: 7, to: Int(h) - 7, by: 6) {
                        let start = 7 + (row * 17 % 39)
                        for col in stride(from: start, to: Int(w) - 25, by: 57) {
                            paint(CGFloat(col), CGFloat(row), CGFloat(8 + row % 10), 2, "6d382b")
                            paint(CGFloat(col+5), CGFloat(row+2), 6, 1, "552529")
                        }
                    }
                case .well:
                    step(0, 4, "fff3cb")
                    step(0, 4, "9f603b", lift: 2)
                    step(1, 4, "c68b52", lift: 2)
                    step(3, 2, "eac184", lift: 1)
                    paint(5, 3, w-10, 2, "dbab6e")
                case .jade:     raised("603229", "91de9f", "296f59", "194b46", "123737")
                case .cinnabar: raised("622525", "ffac67", "b43e30", "862732", "561f2b")
                case .walnut:   raised("502329", "e5934b", "81412c", "612b27", "45202a")
                case .paper:    raised("a4653b", "fff7c7", "f8da9f", "e5ac67", "c38147")
                }
            }
        }
        .allowsHitTesting(false)
    }
}

struct JadeButtonStyle: ButtonStyle {
    let finish: JadeSurface.Finish
    var inset: CGFloat = 10
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(finish == .paper ? JadePaper.wood : JadePaper.parchment)
            .padding(.horizontal, inset)
            .padding(.bottom, 2)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(JadeSurface(finish: finish, pressed: configuration.isPressed))
            .contentShape(Rectangle())
            .offset(y: configuration.isPressed ? 2 : 0)
            .opacity(enabled ? 1 : 0.64)
    }
}

/// Small hand-pixelled marks for the controls, independent of SF Symbols.
struct JadeMark: View {
    enum Kind { case close, next, back, sprout, look, speech, bookmark, saved }
    let kind: Kind
    var size: CGFloat = 18

    private var rows: [Int] {
        switch kind {
        case .close:  [0, 198, 238, 124, 56, 124, 238, 198, 0]
        case .next:   [0, 96, 112, 120, 124, 120, 112, 96, 0]
        case .back:   [0, 12, 28, 60, 124, 60, 28, 12, 0]
        case .sprout: [0, 7, 207, 238, 116, 56, 16, 16, 124]
        case .look:   [0, 56, 198, 273, 313, 273, 198, 56, 0]
        case .speech: [0, 254, 257, 257, 341, 257, 318, 192, 128]
        case .bookmark: [254, 130, 130, 130, 130, 146, 170, 198, 130]
        case .saved: [254, 254, 254, 254, 254, 238, 198, 130, 0]
        }
    }

    var body: some View {
        Canvas { context, bounds in
            let unit = bounds.width / 9
            var pixels = Path()
            for (y, row) in rows.enumerated() {
                for x in 0..<9 where row & (256 >> x) != 0 {
                    pixels.addRect(CGRect(x: CGFloat(x) * unit, y: CGFloat(y) * unit, width: unit, height: unit))
                }
            }
            context.fill(pixels, with: .foreground, style: FillStyle(antialiased: false))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
