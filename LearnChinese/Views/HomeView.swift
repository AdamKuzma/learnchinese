//
//  HomeView.swift
//  LearnChinese
//

import SwiftUI
import SwiftData
import UIKit

struct HomeView: View {
    @EnvironmentObject private var blocker: AppBlocker
    @Environment(\.modelContext) private var modelContext
    @Query private var cards: [Flashcard]
    @Query private var progressRecords: [ItemProgress]

    @State private var showQuiz = false
    @State private var showProfile = false
    @State private var profileImage: UIImage?

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(greeting)
                        .font(.title2.weight(.medium))
                        .foregroundStyle(Color.appForeground)
                        .accessibilityAddTraits(.isHeader)

                    LessonQueueLine(summary: lessonQueueSummary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 16)
            }
            .listRowInsets(EdgeInsets(top: 20, leading: 4, bottom: 8, trailing: 4))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)

            Section {
                NavigationLink {
                    ManageCardsView(kind: .vocabulary)
                } label: {
                    Label {
                        HStack(spacing: 6) {
                            Text("Vocabulary")
                            Text("\(vocabularyCards.count)")
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "book.closed.fill")
                    }
                }
            }
            .appListRowBackground()

            Section {
                NavigationLink {
                    ThemesView()
                } label: {
                    Label("Themes", systemImage: "square.grid.2x2.fill")
                }
            }
            .appListRowBackground()

            Section {
                NavigationLink {
                    ManageCardsView(kind: .grammar)
                } label: {
                    Label {
                        HStack(spacing: 6) {
                            Text("Grammar")
                            Text("\(grammarCards.count)")
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "text.book.closed.fill")
                    }
                }
            }
            .appListRowBackground()

            Section {
                NavigationLink {
                    WordMapPromptView()
                } label: {
                    Label("Map", systemImage: "map.fill")
                }
            }
            .appListRowBackground()

            Section {
                Button {
                    showQuiz = true
                } label: {
                    HStack {
                        Label("Start Lesson", systemImage: "play.fill")
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
                .disabled(!canStartQuiz)
            } footer: {
                if !canStartQuiz {
                    Text(quizDisabledReason)
                }
            }
            .appListRowBackground()
        }
        .appListChrome()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    showProfile = true
                } label: {
                    ProfileAvatarImage(image: profileImage, size: 32)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Profile")
            }
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    SettingsView()
                } label: {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel("Settings")
            }
        }
        .sheet(isPresented: $showProfile) {
            ProfileView(profileImage: profileImage)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showQuiz) {
            NavigationStack {
                QuizView(cards: vocabularyCards)
            }
            .appScreenBackground()
        }
        .onAppear {
            blocker.refreshShieldState()
            loadProfilePhoto()
            Flashcard.restoreSavedKinds(in: modelContext)
            Flashcard.capitalizeStoredVocabularyEnglish(in: modelContext)
            Flashcard.repairSavedMistakes(in: modelContext)
            ProgressService.seedFSRSIfNeeded(in: modelContext)
            FlashcardDetailsPrefetcher.shared.prefetchMissingDetails(in: modelContext)
        }
        .onChange(of: showProfile) { _, isShowing in
            if !isShowing {
                loadProfilePhoto()
            }
        }
    }

    private func loadProfilePhoto() {
        if let data = SharedStore.profilePhotoData {
            profileImage = UIImage(data: data)
        } else {
            profileImage = nil
        }
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Good Morning"
        case 12..<17: return "Good Afternoon"
        default: return "Good Evening"
        }
    }

    private var vocabularyCards: [Flashcard] {
        cards.filter { $0.cardKind == .vocabulary }
    }

    private var grammarCards: [Flashcard] {
        cards.filter { $0.cardKind == .grammar }
    }

    private var canStartQuiz: Bool {
        !vocabularyCards.isEmpty && blocker.hasBlockedApps
    }

    private var quizDisabledReason: String {
        if !blocker.hasBlockedApps {
            return "Select at least one app to block first."
        }
        if vocabularyCards.isEmpty {
            return "Add at least 1 vocabulary word to start a lesson."
        }
        return ""
    }

    private var lessonQueueSummary: String {
        let counts = LessonScheduler.queueCounts(cards: vocabularyCards, progress: progressRecords)
        return "\(counts.due) due \u{00B7} \(counts.new) new"
    }
}

private struct LessonQueueLine: View {
    @EnvironmentObject private var blocker: AppBlocker
    let summary: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if !blocker.isAuthorized {
                Button("Grant Screen Time access") {
                    Task { await blocker.requestAuthorization() }
                }
                .font(.subheadline)
            }
        }
    }
}
