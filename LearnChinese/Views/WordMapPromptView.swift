import SwiftData
import SwiftUI
import UIKit

struct WordMapPromptView: View {
    @Query(sort: \Flashcard.createdAt, order: .reverse) private var cards: [Flashcard]
    @FocusState private var focused: Bool
    @State private var prompt = ""
    @State private var request: String?
    @State private var map: WordMap?
    @State private var showingMap = false
    @State private var message: String?
    @State private var didAutofocusPrompt = false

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
                .padding(.bottom, 18)
            }
        }
        .padding(.horizontal, 22)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
        .foregroundStyle(MapInk.text)
        .background(MapInk.paper.ignoresSafeArea())
        .background {
            AfterNavigationTransition {
                // Focus only on the first settled appearance so returning from
                // the map or journal does not reopen the keyboard mid-pop.
                guard !didAutofocusPrompt, request == nil else { return }
                didAutofocusPrompt = true
                focused = true
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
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
                let result = try await WordMapBuilder.generate(prompt: request, cards: cards, useAI: true)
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
                message = "OpenAI couldn’t build this map. Try again."
            }
        }
    }
}

/// Calls `onSettled` after the hosting navigation transition has fully finished,
/// so focusing a field raises the keyboard from the bottom instead of sliding it
/// in with the push.
private struct AfterNavigationTransition: UIViewControllerRepresentable {
    var onSettled: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIViewController(context: Context) -> Observer {
        let observer = Observer()
        observer.onSettled = onSettled
        observer.session = context.coordinator
        return observer
    }

    func updateUIViewController(_ observer: Observer, context: Context) {
        observer.onSettled = onSettled
        observer.session = context.coordinator
    }

    final class Coordinator {
        var generation = 0
    }

    final class Observer: UIViewController {
        var onSettled: (() -> Void)?
        var session: Coordinator?
        private var waitingForTransition = false
        private var didNotifySettled = false

        override func loadView() {
            let view = UIView()
            view.isUserInteractionEnabled = false
            view.backgroundColor = .clear
            self.view = view
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            waitingForTransition = false
            didNotifySettled = false
            guard let transition = navigationTransitionCoordinator, transition.isAnimated else { return }
            waitingForTransition = true
            let generation = (session?.generation ?? 0) + 1
            session?.generation = generation
            transition.animate(alongsideTransition: nil) { [weak self] context in
                guard let self else { return }
                self.waitingForTransition = false
                guard !context.isCancelled, self.session?.generation == generation else { return }
                self.notifySettled()
            }
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            // Non-animated appearances have no coordinator; the view is already settled.
            guard !waitingForTransition else { return }
            notifySettled()
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            waitingForTransition = false
            session?.generation += 1
        }

        private func notifySettled() {
            guard !didNotifySettled else { return }
            didNotifySettled = true
            // Next turn so the settled layout is on screen and the keyboard
            // can animate up independently of the navigation transition.
            DispatchQueue.main.async { [weak self] in
                guard let self, self.view.window != nil else { return }
                self.onSettled?()
            }
        }

        private var navigationTransitionCoordinator: UIViewControllerTransitionCoordinator? {
            var current: UIViewController? = self
            var last: UIViewController = self
            while let viewController = current {
                if let transition = viewController.transitionCoordinator {
                    return transition
                }
                last = viewController
                current = viewController.parent
            }
            return last.navigationController?.transitionCoordinator
        }
    }
}
