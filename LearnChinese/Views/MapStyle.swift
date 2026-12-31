import SwiftUI

enum MapInk {
    static let paper = adaptive(0xF8F7F4, 0x191917)
    static let text = adaptive(0x272622, 0xF5F3ED)
    static let secondary = adaptive(0x726E65, 0xB6B3AA)
    static let thread = adaptive(0xC8C4BA, 0x595751)
    static let accent = adaptive(0xEF6529, 0xFF9659)
    static let surface = adaptive(0xFFFFFF, 0x302F2C)

    private static func adaptive(_ light: Int, _ dark: Int) -> Color {
        Color(uiColor: UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        })
    }
}

extension View {
    func mapSurface<S: InsettableShape>(_ shape: S) -> some View {
        self
            .background(MapInk.surface.opacity(0.88), in: shape)
            .background(.thinMaterial, in: shape)
            .overlay(shape.strokeBorder(.white.opacity(0.14), lineWidth: 1))
            .overlay(shape.stroke(.black.opacity(0.055), lineWidth: 0.7))
            .shadow(color: .black.opacity(0.045), radius: 2, y: 1)
            .shadow(color: .black.opacity(0.055), radius: 10, y: 5)
    }
}

struct MapPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(.easeOut(duration: 0.13), value: configuration.isPressed)
    }
}

/// An original mandarin drawn in a 100-point square, shared by the prompt and map.
struct MapMandarin: View {
    var loading = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let moving = loading && !reduceMotion
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !moving)) { timeline in
            let phase = moving ? sin(timeline.date.timeIntervalSinceReferenceDate * 6) : 0
            Canvas { context, size in
                context.scaleBy(x: size.width / 100, y: size.height / 100)
                context.translateBy(x: 50, y: 57 + 3 * phase)
                context.rotate(by: .degrees(-6 + 6 * phase))
                context.translateBy(x: -50, y: -57)

                var fruit = Path()
                fruit.move(to: CGPoint(x: 49, y: 26))
                fruit.addCurve(to: CGPoint(x: 9, y: 61), control1: CGPoint(x: 26, y: 21), control2: CGPoint(x: 9, y: 38))
                fruit.addCurve(to: CGPoint(x: 51, y: 94), control1: CGPoint(x: 10, y: 84), control2: CGPoint(x: 28, y: 94))
                fruit.addCurve(to: CGPoint(x: 91, y: 59), control1: CGPoint(x: 75, y: 94), control2: CGPoint(x: 92, y: 80))
                fruit.addCurve(to: CGPoint(x: 49, y: 26), control1: CGPoint(x: 90, y: 39), control2: CGPoint(x: 74, y: 21))
                context.fill(fruit, with: .radialGradient(
                    Gradient(colors: [Color(red: 1, green: 0.69, blue: 0.23),
                                      Color(red: 1, green: 0.48, blue: 0.10), MapInk.accent]),
                    center: CGPoint(x: 32, y: 37), startRadius: 0, endRadius: 64))

                var leaf = Path()
                leaf.move(to: CGPoint(x: 49, y: 28))
                leaf.addQuadCurve(to: CGPoint(x: 84, y: 9), control: CGPoint(x: 53, y: 1 + 4 * phase))
                leaf.addQuadCurve(to: CGPoint(x: 49, y: 28), control: CGPoint(x: 74, y: 33))
                context.fill(leaf, with: .color(Color(red: 0.29, green: 0.48, blue: 0.24)))
                var stem = Path()
                stem.move(to: CGPoint(x: 50, y: 29))
                stem.addQuadCurve(to: CGPoint(x: 43, y: 14), control: CGPoint(x: 49, y: 20))
                context.stroke(stem, with: .color(Color(red: 0.26, green: 0.31, blue: 0.14)),
                               style: StrokeStyle(lineWidth: 4, lineCap: .round))

                let ink = Color(red: 0.21, green: 0.12, blue: 0.065)
                for x: CGFloat in [35, 62] {
                    context.fill(Path(ellipseIn: CGRect(x: x, y: 54, width: 5, height: 8)), with: .color(ink))
                }
                var smile = Path()
                smile.move(to: CGPoint(x: 45, y: 63))
                smile.addQuadCurve(to: CGPoint(x: 57, y: 63), control: CGPoint(x: 51, y: 71))
                context.stroke(smile, with: .color(ink), style: StrokeStyle(lineWidth: 2.7, lineCap: .round))
                for x: CGFloat in [23, 70] {
                    context.fill(Path(ellipseIn: CGRect(x: x, y: 63, width: 10, height: 5)),
                                 with: .color(.red.opacity(0.32)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
