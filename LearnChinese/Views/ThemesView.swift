//
//  ThemesView.swift
//  LearnChinese
//

import SwiftUI
import SwiftData

struct ThemesView: View {
    @Query(sort: \Flashcard.createdAt, order: .reverse) private var allCards: [Flashcard]
    @Query private var progressRecords: [ItemProgress]

    @State private var searchText = ""
    @State private var selectedCard: Flashcard?
    @State private var openedThemeID: String?

    private var vocabularyCards: [Flashcard] {
        allCards.filter { $0.cardKind == .vocabulary }
    }

    private var groups: [VocabularyThemeGroup] {
        VocabularyThemes.groups(for: vocabularyCards)
    }

    private var isSearching: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        List {
            if vocabularyCards.isEmpty {
                ContentUnavailableView(
                    "No vocabulary yet",
                    systemImage: "square.grid.2x2",
                    description: Text("Saved words show up here, grouped by theme.")
                )
                .appListRowBackground()
            } else if isSearching {
                searchResults
            } else {
                themeIndex
            }
        }
        .appListChrome()
        .navigationTitle("Themes")
        .searchable(
            text: $searchText,
            placement: .navigationBarDrawer(displayMode: .automatic),
            prompt: "Search words"
        )
        .sheet(item: $selectedCard) { card in
            FlashcardDetailsSheet(card: card)
        }
        .navigationDestination(item: $openedThemeID) { id in
            if let group = groups.first(where: { $0.id == id }) {
                ThemeDetailView(group: group)
            }
        }
    }

    @ViewBuilder
    private var themeIndex: some View {
        let all = groups
        ForEach(Array(VocabularyThemeKind.allCases.enumerated()), id: \.element) { index, kind in
            let kindGroups = all.filter { $0.theme?.kind == kind }
            if !kindGroups.isEmpty {
                Section {
                    AppSectionHeader(title: kind.title)
                        .padding(.top, index == 0 ? 0 : 16)
                        .appListSectionTitle()
                    themeRows(kindGroups)
                }
            }
        }

        if let unsorted = all.first(where: { $0.theme == nil }) {
            Section {
                AppSectionHeader(title: "Not themed yet")
                    .padding(.top, 16)
                    .appListSectionTitle()
                themeRows([unsorted])
            }
        }
    }

    private func themeRows(_ rows: [VocabularyThemeGroup]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, group in
                if index > 0 {
                    Color.appSecondaryBorder
                        .frame(height: 0.5)
                }
                Button {
                    openedThemeID = group.id
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: group.theme?.systemImage ?? "tray")
                            .frame(width: 24)
                            .foregroundStyle(.secondary)
                        Text(group.theme?.title ?? "Other words")
                            .foregroundStyle(Color.appForeground)
                        Spacer()
                        Text("\(group.cards.count)")
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .appListRowBackground()
    }

    @ViewBuilder
    private var searchResults: some View {
        let matches = VocabularyThemes.groups(for: FlashcardSearch.filter(vocabularyCards, query: searchText))
        if matches.isEmpty {
            ContentUnavailableView.search(text: searchText)
                .appListRowBackground()
        } else {
            ForEach(Array(matches.enumerated()), id: \.element.id) { index, group in
                Section {
                    AppSectionHeader(title: group.theme?.title ?? "Not themed yet")
                        .padding(.top, index == 0 ? 0 : 16)
                        .appListSectionTitle()
                    ForEach(group.cards) { card in
                        VocabularyCardRow(
                            card: card,
                            stars: VocabStars.count(for: ItemProgress.matching(card, in: progressRecords))
                        ) {
                            selectedCard = card
                        }
                    }
                }
            }
        }
    }
}

private struct ThemeDetailView: View {
    let group: VocabularyThemeGroup

    @Query private var progressRecords: [ItemProgress]
    @State private var selectedCard: Flashcard?

    var body: some View {
        List {
            if let hook = group.theme?.hook {
                Section {
                    appLabeledCard(title: "Picture this") {
                        Text(hook)
                            .font(.subheadline)
                    }
                }
            }

            Section {
                AppSectionHeader(title: group.cards.count == 1 ? "1 word" : "\(group.cards.count) words")
                    .padding(.top, group.theme == nil ? 0 : 16)
                    .appListSectionTitle()
                ForEach(group.cards) { card in
                    VocabularyCardRow(
                        card: card,
                        stars: VocabStars.count(for: ItemProgress.matching(card, in: progressRecords))
                    ) {
                        selectedCard = card
                    }
                }
            }
        }
        .appListChrome()
        .navigationTitle(group.theme?.title ?? "Not themed yet")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedCard) { card in
            FlashcardDetailsSheet(card: card)
        }
    }
}
