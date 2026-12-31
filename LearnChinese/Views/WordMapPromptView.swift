import SwiftData
import SwiftUI

struct WordMapPromptView: View {
    @Query(sort: \Flashcard.createdAt, order: .reverse) private var cards: [Flashcard]
    @AppStorage("wordMap.useAI") private var useAI = true
    @FocusState private var focused: Bool
    @State private var prompt = ""
    @State private var request: String?
    @State private var map: WordMap?
    @State private var showingMap = false
    @State private var message: String?

    private var trimmed: String { prompt.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            MapMandarin(loading: request != nil)
                .frame(width: 84, height: 84)
                .shadow(color: MapInk.accent.opacity(0.13), radius: 8, y: 6)
                .padding(.bottom, 18)
            Text(request ?? "What’s on your mind?")
                .font(.title3.weight(.medium))
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .padding(.bottom, 24)
            if let request {
                ProgressView()
                    .tint(MapInk.secondary)
                    .accessibilityLabel("Building map for \(request)")
                Button("Cancel") { self.request = nil }
                    .font(.subheadline)
                    .foregroundStyle(MapInk.secondary)
                    .frame(height: 48)
                Spacer(minLength: 0)
            } else {
                Spacer(minLength: 0)
                if let message {
                    Text(message)
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .padding(.bottom, 12)
                }
                HStack(spacing: 8) {
                    TextField("What’s on your mind?", text: $prompt,
                              prompt: Text("Waiting at the airport…").foregroundStyle(MapInk.secondary),
                              axis: .vertical)
                        .font(.body)
                        .lineLimit(1...4)
                        .focused($focused)
                        .onChange(of: prompt) { _, value in
                            message = nil
                            if value.count > 500 { prompt = String(value.prefix(500)) }
                        }
                    Button {
                        focused = false
                        message = nil
                        request = trimmed
                    } label: {
                        Image(systemName: "arrow.up")
                            .font(.body.bold())
                            .frame(width: 44, height: 44)
                            .foregroundStyle(MapInk.paper)
                            .background(MapInk.text.opacity(trimmed.isEmpty ? 0.42 : 1), in: Circle())
                            .animation(.easeOut(duration: 0.16), value: trimmed.isEmpty)
                    }
                    .buttonStyle(MapPressStyle())
                    .disabled(trimmed.isEmpty)
                    .accessibilityLabel("Build map")
                }
                .padding(7)
                .padding(.leading, 14)
                .mapSurface(RoundedRectangle(cornerRadius: 29))
                .layoutPriority(1)

                Menu {
                    Section("OpenAI receives your prompt and saved Chinese words. Journal text stays on your device.") {
                        Picker("Map generation", selection: $useAI) {
                            Text("OpenAI").tag(true)
                            Text("On device").tag(false)
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(useAI ? "OpenAI" : "On device")
                        Image(systemName: "chevron.down").font(.caption2.weight(.semibold))
                    }
                    .font(.subheadline.weight(.medium))
                    .frame(height: 48)
                }
                .tint(MapInk.secondary)
                .accessibilityHint(useAI ? "Sends the prompt and saved Chinese words to OpenAI" : "Uses local words only")
            }
        }
        .padding(.horizontal, 22)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
        .foregroundStyle(MapInk.text)
        .background(MapInk.paper.ignoresSafeArea())
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if request == nil {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        MapJournalHistory()
                    } label: {
                        Image(systemName: "clock.arrow.circlepath")
                    }
                    .accessibilityLabel("Journal history")
                }
            }
        }
        .navigationDestination(isPresented: $showingMap) {
            if let map { WordMapView(map: map) }
        }
        .task(id: request) {
            guard let request else { return }
            defer { if !Task.isCancelled { self.request = nil } }
            do {
                let result = try await WordMapBuilder.generate(prompt: request, cards: cards, useAI: useAI)
                try Task.checkCancellation()
                map = result
                showingMap = true
            } catch where Task.isCancelled {
                return
            } catch WordMapBuilder.Failure.insufficientVocabulary(let missing) {
                message = "Save \(missing) more \(missing == 1 ? "word" : "words") to build a map of \(WordMapBuilder.minimumWords)."
            } catch WordMapBuilder.Failure.noMatches {
                message = "No matching words. Try another scene."
            } catch {
                message = "OpenAI couldn’t build this map. Try again or choose On device."
            }
        }
    }
}
