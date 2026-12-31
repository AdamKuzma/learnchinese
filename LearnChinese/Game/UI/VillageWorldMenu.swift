import SwiftUI
import UniformTypeIdentifiers

/// Standalone exploration keeps story quest flags, NPC slots and saves tied
/// to their original locations. A Files export can also be tested on device.
struct VillageWorldMenu: View {
    private struct Visit: Identifiable {
        let id = UUID()
        let world: JadeWorld
        let art: JadeArt
        let start: JadeMap
    }

    @State private var visit: Visit?
    @State private var importing = false
    @State private var problem: String?

    var body: some View {
        Menu {
            if let url = Bundle.main.url(forResource: "JadeWorld", withExtension: "json") {
                Button("探索已发布的世界", systemImage: "map") { open(url) }
            }
            Button("从文件打开世界…", systemImage: "folder") { importing = true }
        } label: {
            Label("世界", systemImage: "map.fill")
                .font(.subheadline.bold())
                .padding(.horizontal, 14).frame(height: 44)
                .foregroundStyle(.white)
                .background(.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 12))
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url):
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                open(url)
            case .failure(let error): problem = error.localizedDescription
            }
        }
        .fullScreenCover(item: $visit) { session in
            JadePlayView(world: session.world, art: session.art, start: session.start)
                .overlay(alignment: .topTrailing) {
                    Button { visit = nil } label: {
                        JadeMark(kind: .close)
                    }
                    .buttonStyle(JadeButtonStyle(finish: .walnut))
                    .frame(width: 48, height: 48)
                    .accessibilityLabel("离开世界")
                }
                .background(Color.black)
        }
        .alert("无法打开世界", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("确定") { problem = nil }
        } message: { Text(problem ?? "") }
    }

    private func open(_ url: URL) {
        do {
            let art = try JadeArt()
            let world = try JadeWorld.read(url, art: art).publication(art: art)
            art.install(world.imports)
            if let start = world.map(world.start) { visit = Visit(world: world, art: art, start: start) }
        } catch {
            problem = error.localizedDescription
        }
    }
}
