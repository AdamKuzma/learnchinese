import SwiftUI

/// The host sheet owns the scroll view and full-size character preview.
struct AppearanceEditor: View {
    @Binding var appearance: JadeAppearance
    private typealias Look = JadeAppearance

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Text("Face").font(.headline)
                Picker("Face", selection: $appearance.face) {
                    ForEach(Look.Face.allCases, id: \.self) { face in
                        Text(face.rawValue).tag(face)
                    }
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: 170)
                Spacer()
                Button(action: randomize) {
                    Label("Randomize", systemImage: "shuffle")
                }
                .help("Shuffle the entire appearance")
            }
            swatches("Skin", \.skin) { $0.ramp[2] }
            swatches("Eyes", \.eyes) { $0.color }

            Divider()
            options("Hairstyle", \.hair, columns: 8, height: 26)
            swatches("Hair color", \.hairColor) { $0.ramp[2] }

            Divider()
            options("Outfit", \.outfit, columns: 5, height: 40)
            swatches("Fabric", \.fabric) { $0.ramp[2] }
            swatches("Trim", \.trim) { $0.ramp[2] }

            Divider()
            options("Accessory", \.accessory, columns: 8, height: 24)
        }
    }

    private func options<Value>(_ title: String, _ path: WritableKeyPath<Look, Value>,
                                columns: Int, height: Int) -> some View
    where Value: CaseIterable & RawRepresentable & Hashable, Value.RawValue == String {
        let grid = Array(repeating: GridItem(.flexible(minimum: 52), spacing: 6), count: columns)
        return VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title).font(.headline)
                Text(appearance[keyPath: path].rawValue).foregroundStyle(.secondary)
            }
            LazyVGrid(columns: grid, spacing: 6) {
                ForEach(Array(Value.allCases), id: \.self) { option in
                    let selected = appearance[keyPath: path] == option
                    let image = thumbnail(path, option, height: height)
                    Button {
                        appearance[keyPath: path] = option
                    } label: {
                        VStack(spacing: 4) {
                            Image(decorative: image, scale: 1)
                                .resizable().interpolation(.none)
                                .frame(width: 52, height: CGFloat(height * 2))
                            Text(option.rawValue)
                                .font(.system(size: 10, weight: selected ? .semibold : .regular))
                                .lineLimit(1).minimumScaleFactor(0.85)
                                .foregroundStyle(selected ? .primary : .secondary)
                        }
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(TileStyle(selected: selected))
                    .accessibilityLabel("\(title): \(option.rawValue)")
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }

    private func thumbnail<Value>(_ path: WritableKeyPath<Look, Value>, _ value: Value,
                                  height: Int) -> CGImage {
        var sample = appearance
        // Don't let a headband or flower hide the shape of a fringe.
        if path == \Look.hair { sample.accessory = .none }
        sample[keyPath: path] = value
        let image = sample.sprite()
        guard height < image.height else { return image }
        return image.cropping(to: CGRect(x: 0, y: 0, width: image.width, height: height)) ?? image
    }

    private func swatches<Value>(_ title: String, _ path: WritableKeyPath<Look, Value>,
                                 rgb: @escaping (Value) -> UInt32) -> some View
    where Value: CaseIterable & RawRepresentable & Hashable, Value.RawValue == String {
        HStack(spacing: 8) {
            Text(title).font(.subheadline.weight(.medium))
                .frame(width: 65, alignment: .leading)
            ForEach(Array(Value.allCases), id: \.self) { value in
                let name = value.rawValue.capitalized
                let selected = appearance[keyPath: path] == value
                let color = rgb(value)
                Button {
                    appearance[keyPath: path] = value
                } label: {
                    Circle()
                        .fill(Color(.sRGB, red: Double(color >> 16) / 255,
                                    green: Double((color >> 8) & 255) / 255,
                                    blue: Double(color & 255) / 255))
                        .overlay(Circle().strokeBorder(.white.opacity(0.18)))
                        .padding(3)
                        .overlay {
                            if selected { Circle().strokeBorder(.primary, lineWidth: 1.5) }
                        }
                        .frame(width: 29, height: 29)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain).help(name)
                .accessibilityLabel("\(title): \(name)")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    private func randomize() {
        var next = Look()
        next.face = Bool.random() ? .female : .male
        next.skin = Look.Skin.allCases.randomElement()!
        next.hair = Look.Hair.allCases.randomElement()!
        next.hairColor = Look.HairColor.allCases.randomElement()!
        next.eyes = Look.Eyes.allCases.randomElement()!
        next.outfit = Look.Outfit.allCases.randomElement()!
        next.fabric = Look.Silk.allCases.randomElement()!
        next.trim = Look.Silk.allCases.filter { $0 != next.fabric }.randomElement()!
        next.accessory = Look.Accessory.allCases.filter {
            if next.face == .female && ($0 == .beard || $0 == .moustache) { return false }
            if next.hair == .bald && ($0 == .blossom || $0 == .pin) { return false }
            return true
        }.randomElement()!
        appearance = next
    }

    private struct TileStyle: ButtonStyle {
        let selected: Bool
        func makeBody(configuration: Configuration) -> some View {
            let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
            configuration.label
                .background(shape.fill(.primary.opacity(selected ? 0.13 : 0.055)))
                .overlay(shape.strokeBorder(.primary.opacity(selected ? 0.8 : 0.09),
                                            lineWidth: selected ? 1.5 : 1))
                .opacity(configuration.isPressed ? 0.6 : 1)
        }
    }
}
