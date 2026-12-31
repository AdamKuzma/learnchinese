import SwiftUI

@main
struct StudioApp: App {
    @NSApplicationDelegateAdaptor(StudioDelegate.self) private var delegate
    @State private var studio: Studio

    init() {
        do {
            let art = try JadeArt()
            let session = Studio(art: art, world: try StarterWorld.anji(art))
            session.resume()
            _studio = State(initialValue: session)
        } catch {
            NSAlert(error: error).runModal()
            exit(1)
        }
    }

    var body: some Scene {
        Window("Jade Studio", id: "world") {
            StudioLayout(studio: studio)
                .preferredColorScheme(.dark)
                .tint(.jade)
                .frame(minWidth: 1090, minHeight: 680)
                .onAppear {
                    delegate.studio = studio
                    VoiceAccount.shared.load()
                    NSApp.activate(ignoringOtherApps: true)
                }
        }
        .windowResizability(.contentMinSize)
        .defaultSize(width: 1470, height: 940)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Project…") { studio.sheet = .newProject }.keyboardShortcut("n")
                Button("Open Project…") { studio.open() }.keyboardShortcut("o")
                Button("Open Anji Village") {
                    do { try studio.openAnjiVillage() }
                    catch { studio.error = error.localizedDescription }
                }.disabled(studio.characterDraft != nil)
                Button("Open Sample World") {
                    if studio.flush() { studio.replace(StarterWorld.make(studio.art)) }
                }
                Divider()
                Button("New Map…") { studio.sheet = .newMap }.keyboardShortcut("n", modifiers: [.command, .shift])
                Button("New Character…") { studio.characterDraft = JadeCharacter() }
                    .keyboardShortcut("n", modifiers: [.command, .option]).disabled(studio.playing)
                Button("Import PNG…") { studio.pickImage() }.keyboardShortcut("i")
            }
            CommandGroup(replacing: .saveItem) {
                Button("Save Project") { studio.save() }.keyboardShortcut("s").disabled(studio.characterDraft != nil)
                Button("Save Project As…") { studio.save(as: true) }.keyboardShortcut("s", modifiers: [.command, .shift])
                Button("Publish World…") { studio.publish() }.keyboardShortcut("p", modifiers: [.command, .shift])
                Button("Reveal Project") {
                    if let url = studio.url { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                }.disabled(studio.url == nil)
            }
            CommandGroup(replacing: .undoRedo) {
                Button("Undo") { studio.undo() }.keyboardShortcut("z")
                    .disabled(studio.playing || studio.characterDraft != nil || studio.history.isEmpty)
                Button("Redo") { studio.undo(redo: true) }.keyboardShortcut("z", modifiers: [.command, .shift])
                    .disabled(studio.playing || studio.characterDraft != nil || studio.future.isEmpty)
            }
            CommandMenu("World") {
                Button(studio.playing ? "End Playtest" : "Playtest") { studio.togglePlay() }.keyboardShortcut("r")
                    .disabled(studio.characterDraft != nil)
                Button("Play from Selected Map") { studio.togglePlay(fromSelectedMap: true) }
                    .disabled(studio.playing || studio.characterDraft != nil)
                Divider()
                Button("Duplicate Selection") { studio.paste(studio.selectedObjects, shift: CGPoint(x: 24, y: 0)) }
                    .keyboardShortcut("d").disabled(studio.selection.isEmpty || studio.playing)
                Button("Create Prefab…") { studio.sheet = .prefab }.keyboardShortcut("k")
                    .disabled(studio.selection.isEmpty || studio.playing)
                Button("Fit Map") { studio.surface?.fit() }.keyboardShortcut("0")
                Button("Zoom In") { studio.surface?.zoom(1.2) }.keyboardShortcut("=")
                Button("Zoom Out") { studio.surface?.zoom(1/1.2) }.keyboardShortcut("-")
                Toggle("Grid", isOn: $studio.showGrid).keyboardShortcut("'")
                Toggle("Snap", isOn: $studio.snap).keyboardShortcut(";")
            }
        }
    }
}

final class StudioDelegate: NSObject, NSApplicationDelegate {
    weak var studio: Studio?

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let studio, !studio.flush() else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = "Couldn’t save your world"
        alert.informativeText = studio.error ?? "Save a copy before closing."
        alert.addButton(withTitle: "Save As…")
        alert.addButton(withTitle: "Keep Editing")
        alert.addButton(withTitle: "Discard Changes")
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            studio.save(as: true)
            return studio.dirty || !studio.saveProgress() ? .terminateCancel : .terminateNow
        case .alertThirdButtonReturn: return .terminateNow
        default: return .terminateCancel
        }
    }
}
