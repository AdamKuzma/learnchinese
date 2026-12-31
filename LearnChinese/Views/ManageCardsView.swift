//
//  ManageCardsView.swift
//  LearnChinese
//

import SwiftUI
import SwiftData
import UIKit

struct ManageCardsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Flashcard.createdAt, order: .reverse) private var allCards: [Flashcard]
    @Query private var progressRecords: [ItemProgress]

    let kind: FlashcardKind

    @State private var showAdd = false
    @State private var selectedCard: Flashcard?
    @State private var searchText = ""
    @AppStorage("vocabularySortMode") private var sortModeRaw = VocabularySortMode.recent.rawValue
    @AppStorage("vocabularySortAscending") private var sortAscending = false

    private var sortMode: VocabularySortMode {
        get { VocabularySortMode(rawValue: sortModeRaw) ?? .recent }
        nonmutating set { sortModeRaw = newValue.rawValue }
    }

    private var cards: [Flashcard] {
        allCards.filter { $0.cardKind == kind }
    }

    private var filteredCards: [Flashcard] {
        FlashcardSearch.filter(cards, query: searchText)
    }

    private var listSections: [VocabularyListSection] {
        guard kind == .vocabulary else {
            return [VocabularyListSection(id: "all", title: nil, cards: filteredCards)]
        }
        return VocabularyListSorter.sections(
            cards: filteredCards,
            mode: sortMode,
            ascending: sortAscending,
            progress: progressRecords
        )
    }

    var body: some View {
        List {
            if cards.isEmpty {
                ContentUnavailableView(
                    emptyTitle,
                    systemImage: "rectangle.on.rectangle",
                    description: Text(emptyDescription)
                )
                .appListRowBackground()
            } else if filteredCards.isEmpty {
                ContentUnavailableView.search(text: searchText)
                    .appListRowBackground()
            } else {
                ForEach(Array(listSections.enumerated()), id: \.element.id) { index, section in
                    Section {
                        if let title = section.title {
                            AppSectionHeader(title: title)
                                .padding(.top, index == 0 ? 0 : 16)
                                .appListSectionTitle()
                        }

                        ForEach(section.cards) { card in
                            vocabularyRow(card)
                        }
                        .onDelete { offsets in
                            delete(from: section.cards, offsets: offsets)
                        }
                    }
                }
            }
        }
        .appListChrome()
        .navigationTitle(kind == .grammar ? "Grammar" : "Vocabulary")
        .searchable(
            text: $searchText,
            placement: .navigationBarDrawer(displayMode: .automatic),
            prompt: "Search"
        )
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if kind == .vocabulary {
                    sortMenu
                }
                Button {
                    showAdd = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showAdd) {
            NavigationStack {
                AddCardView(kind: kind)
            }
            .appScreenBackground()
        }
        .sheet(item: $selectedCard) { card in
            FlashcardDetailsSheet(card: card)
        }
    }

    private var emptyTitle: String {
        kind == .grammar ? "No grammar yet" : "No vocabulary yet"
    }

    private var emptyDescription: String {
        kind == .grammar
            ? "Add grammar points you want to remember."
            : "Add Chinese words you want to practice."
    }

    private var sortMenu: some View {
        Menu {
            Section("Sort") {
                Picker("Sort", selection: sortModeBinding) {
                    ForEach(VocabularySortMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.inline)
            }
            Section("Order") {
                Picker("Order", selection: $sortAscending) {
                    Text("Ascending").tag(true)
                    Text("Descending").tag(false)
                }
                .pickerStyle(.inline)
            }
        } label: {
            Image(systemName: "line.3.horizontal.decrease")
        }
        .accessibilityLabel("Sort vocabulary")
    }

    private var sortModeBinding: Binding<VocabularySortMode> {
        Binding(
            get: { sortMode },
            set: { sortMode = $0 }
        )
    }

    private func vocabularyRow(_ card: Flashcard) -> some View {
        VocabularyCardRow(
            card: card,
            stars: kind == .vocabulary
                ? VocabStars.count(for: ItemProgress.matching(card, in: progressRecords))
                : nil
        ) {
            selectedCard = card
        }
    }

    private func delete(from sectionCards: [Flashcard], offsets: IndexSet) {
        for index in offsets {
            context.delete(sectionCards[index])
        }
    }
}

struct VocabularyCardRow: View {
    let card: Flashcard
    /// Nil hides the star rating.
    var stars: Int?
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            ZStack(alignment: .topTrailing) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(card.hanzi)
                        .font(.title3)
                    Text(card.pinyin)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(card.displayEnglish)
                        .font(.subheadline)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, stars == nil ? 0 : 28)

                if let stars {
                    PixelStarRating(count: stars)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .appListRowBackground()
    }
}

struct AddCardView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var savedCards: [Flashcard]

    let kind: FlashcardKind
    var card: Flashcard?

    @State private var hanzi: String
    @State private var pinyin: String
    @State private var english: String
    @State private var autoPinyin: String
    @State private var isSaving = false
    @State private var savedHanzi: String?
    @State private var confirmationTask: Task<Void, Never>?
    @State private var chineseFocusRequest = 0
    @State private var englishFocusRequest = 0
    /// Tallest keyboard seen, so the suggestion bar can show and hide without moving Save.
    @State private var reservedKeyboardHeight: CGFloat = 0
    @State private var keyboardPadding: CGFloat = 0

    init(kind: FlashcardKind, card: Flashcard? = nil) {
        self.kind = kind
        self.card = card
        _hanzi = State(initialValue: card?.hanzi ?? "")
        _pinyin = State(initialValue: card?.pinyin ?? "")
        _english = State(initialValue: card?.displayEnglish ?? "")
        _autoPinyin = State(initialValue: card.map { PinyinLookup.pinyin(for: $0.hanzi) } ?? "")
    }

    private var isEditing: Bool { card != nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                AppLabeledBlock(title: "Chinese") {
                    VStack(alignment: .leading, spacing: 12) {
                        ChinesePreferredTextField(
                            placeholder: kind == .grammar
                                ? "Pattern (e.g. 来不及)"
                                : "Characters (e.g. 你好)",
                            text: $hanzi,
                            focusOnAppear: !isEditing,
                            focusRequest: chineseFocusRequest,
                            onSubmit: { englishFocusRequest += 1 }
                        )
                        .frame(height: 24)

                        EnglishLowercaseTextField(
                            placeholder: "Pinyin (e.g. nǐ hǎo)",
                            text: $pinyin
                        )
                        .frame(height: 24)
                    }
                }

                if !isSaving, let duplicate = duplicateCard {
                    duplicateNotice(duplicate)
                }

                AppLabeledBlock(title: "Meaning") {
                    EnglishTextField(
                        placeholder: kind == .grammar
                            ? "English (e.g. there's not enough time)"
                            : "English (e.g. hello)",
                        text: $english,
                        focusRequest: englishFocusRequest,
                        onSubmit: {
                            guard isValid, !isSaving else { return }
                            save()
                        }
                    )
                    .frame(height: 24)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            saveButton
                .padding(.bottom, keyboardPadding)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .appScreenBackground()
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { notification in
            trackKeyboard(notification)
        }
        .onChange(of: hanzi) { _, newValue in
            fillPinyin(for: newValue)
            if !newValue.isEmpty {
                savedHanzi = nil
            }
        }
        .navigationTitle(navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                }
                .accessibilityLabel("Cancel")
            }
        }
    }

    private var saveButton: some View {
        Button {
            save()
        } label: {
            HStack(spacing: 6) {
                if savedHanzi != nil {
                    Image(systemName: "checkmark")
                    Text("Saved")
                } else {
                    Text("Save")
                }
            }
            .font(.body.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 22)
            .padding(.vertical, 6)
            .contentTransition(.opacity)
            .animation(.snappy, value: savedHanzi)
        }
        .buttonStyle(.glass)
        .controlSize(.large)
        .disabled((!isValid || isSaving) && savedHanzi == nil)
        .allowsHitTesting(isValid && !isSaving)
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 14)
    }

    private var navigationTitle: String {
        if isEditing {
            return kind == .grammar ? "Edit grammar" : "Edit word"
        }
        return kind == .grammar ? "New grammar" : "New word"
    }

    private var isValid: Bool {
        !hanzi.trimmingCharacters(in: .whitespaces).isEmpty &&
        !english.trimmingCharacters(in: .whitespaces).isEmpty &&
        duplicateCard == nil
    }

    private var duplicateCard: Flashcard? {
        let keys = Set(HanziNormalizer.lookupKeys(for: hanzi))
        guard !keys.isEmpty else { return nil }
        return savedCards.first { saved in
            saved.persistentModelID != card?.persistentModelID
                && HanziNormalizer.lookupKeys(for: saved.hanzi).contains { keys.contains($0) }
        }
    }

    private func duplicateNotice(_ duplicate: Flashcard) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("Already in your \(duplicate.cardKind == .grammar ? "grammar" : "vocabulary")")
                    .font(.subheadline.weight(.semibold))
                Text([duplicate.hanzi, duplicate.pinyin, duplicate.displayEnglish]
                    .filter { !$0.isEmpty }
                    .joined(separator: " · "))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 4)
        .accessibilityElement(children: .combine)
    }

    /// Only overwrites pinyin the user hasn't typed themselves.
    private func fillPinyin(for newHanzi: String) {
        let suggestion = PinyinLookup.pinyin(for: newHanzi)
        if pinyin.trimmingCharacters(in: .whitespaces).isEmpty || pinyin == autoPinyin {
            pinyin = suggestion
        }
        autoPinyin = suggestion
    }

    private func save() {
        guard !isSaving else { return }
        isSaving = true

        let trimmedHanzi = hanzi.trimmingCharacters(in: .whitespaces)
        let trimmedPinyin = pinyin.trimmingCharacters(in: .whitespaces)
        var trimmedEnglish = english.trimmingCharacters(in: .whitespaces)
        if kind == .vocabulary {
            trimmedEnglish = trimmedEnglish.capitalizingFirstLetter()
        }

        if let card {
            let coreChanged = card.hanzi != trimmedHanzi
                || card.pinyin != trimmedPinyin
                || card.english != trimmedEnglish
            card.hanzi = trimmedHanzi
            card.pinyin = trimmedPinyin
            card.english = trimmedEnglish
            try? context.save()
            dismiss()
            if coreChanged {
                FlashcardDetailsPrefetcher.shared.prefetch(card, in: context, regenerate: true)
            }
            return
        }

        let card = Flashcard(
            hanzi: trimmedHanzi,
            pinyin: trimmedPinyin,
            english: trimmedEnglish,
            kind: kind
        )
        context.insert(card)
        try? context.save()
        AppHaptics.addedItem()
        FlashcardDetailsPrefetcher.shared.prefetch(card, in: context)

        hanzi = ""
        pinyin = ""
        english = ""
        autoPinyin = ""
        isSaving = false
        chineseFocusRequest += 1
        showSavedConfirmation(for: trimmedHanzi)
    }

    private func trackKeyboard(_ notification: Notification) {
        let lift = keyboardLift(from: notification)
        let duration = notification.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double ?? 0.25
        let nextReserved = max(reservedKeyboardHeight, lift)
        let padding = lift > 0 ? nextReserved : 0
        guard padding != keyboardPadding || nextReserved != reservedKeyboardHeight else { return }
        withAnimation(.easeInOut(duration: duration)) {
            reservedKeyboardHeight = nextReserved
            keyboardPadding = padding
        }
    }

    /// How far the keyboard extends above the home indicator.
    private func keyboardLift(from notification: Notification) -> CGFloat {
        guard let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return 0 }
        let window = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }
        guard let window else { return 0 }
        let overlap = window.bounds.intersection(frame).height
        return max(0, overlap - window.safeAreaInsets.bottom)
    }

    private func showSavedConfirmation(for hanzi: String) {
        confirmationTask?.cancel()
        savedHanzi = hanzi
        confirmationTask = Task {
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            savedHanzi = nil
        }
    }
}

private struct ChinesePreferredTextField: UIViewRepresentable {
    let placeholder: String
    @Binding var text: String
    var focusOnAppear = false
    /// Increment to move focus back to this field.
    var focusRequest = 0
    var onSubmit: () -> Void = {}

    func makeUIView(context: Context) -> PreferredLanguageTextField {
        let textField = PreferredLanguageTextField()
        textField.focusOnAppear = focusOnAppear
        textField.preferredLanguagePrefixes = ["zh-Hans", "zh-Hant", "zh"]
        textField.placeholder = placeholder
        textField.autocapitalizationType = .none
        textField.autocorrectionType = .no
        textField.borderStyle = .none
        textField.returnKeyType = .next
        textField.delegate = context.coordinator
        textField.addTarget(context.coordinator, action: #selector(Coordinator.didChangeText(_:)), for: .editingChanged)
        return textField
    }

    func updateUIView(_ uiView: PreferredLanguageTextField, context: Context) {
        if uiView.text != text {
            uiView.text = text
        }
        uiView.placeholder = placeholder
        context.coordinator.onSubmit = onSubmit
        if context.coordinator.lastFocusRequest != focusRequest {
            context.coordinator.lastFocusRequest = focusRequest
            // Switching first responder inside a SwiftUI update makes the keyboard inset jump.
            DispatchQueue.main.async {
                uiView.becomeFirstResponder()
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        let coordinator = Coordinator(text: $text, onSubmit: onSubmit)
        coordinator.lastFocusRequest = focusRequest
        return coordinator
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        @Binding private var text: String
        var lastFocusRequest = 0
        var onSubmit: () -> Void

        init(text: Binding<String>, onSubmit: @escaping () -> Void) {
            _text = text
            self.onSubmit = onSubmit
        }

        @objc func didChangeText(_ sender: UITextField) {
            text = sender.text ?? ""
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            onSubmit()
            return false
        }
    }
}

private struct EnglishLowercaseTextField: UIViewRepresentable {
    let placeholder: String
    @Binding var text: String

    func makeUIView(context: Context) -> PreferredLanguageTextField {
        let textField = PreferredLanguageTextField()
        textField.placeholder = placeholder
        textField.autocapitalizationType = .none
        textField.autocorrectionType = .no
        textField.borderStyle = .none
        textField.delegate = context.coordinator
        textField.addTarget(context.coordinator, action: #selector(Coordinator.didChangeText(_:)), for: .editingChanged)
        return textField
    }

    func updateUIView(_ uiView: PreferredLanguageTextField, context: Context) {
        if uiView.text != text {
            uiView.text = text
        }
        uiView.placeholder = placeholder
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        @Binding private var text: String

        init(text: Binding<String>) {
            _text = text
        }

        @objc func didChangeText(_ sender: UITextField) {
            text = sender.text ?? ""
        }
    }
}

private struct EnglishTextField: UIViewRepresentable {
    let placeholder: String
    @Binding var text: String
    /// Increment to move focus to this field.
    var focusRequest = 0
    var onSubmit: () -> Void = {}

    func makeUIView(context: Context) -> PreferredLanguageTextField {
        let textField = PreferredLanguageTextField()
        textField.preferredLanguagePrefixes = ["en"]
        textField.placeholder = placeholder
        textField.autocapitalizationType = .sentences
        textField.autocorrectionType = .yes
        textField.inputAssistantItem.allowsHidingShortcuts = false
        textField.borderStyle = .none
        textField.returnKeyType = .done
        textField.delegate = context.coordinator
        textField.addTarget(context.coordinator, action: #selector(Coordinator.didChangeText(_:)), for: .editingChanged)
        return textField
    }

    func updateUIView(_ uiView: PreferredLanguageTextField, context: Context) {
        if uiView.text != text {
            uiView.text = text
        }
        uiView.placeholder = placeholder
        context.coordinator.onSubmit = onSubmit
        if context.coordinator.lastFocusRequest != focusRequest {
            context.coordinator.lastFocusRequest = focusRequest
            DispatchQueue.main.async {
                uiView.becomeFirstResponder()
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        let coordinator = Coordinator(text: $text, onSubmit: onSubmit)
        coordinator.lastFocusRequest = focusRequest
        return coordinator
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        @Binding private var text: String
        var lastFocusRequest = 0
        var onSubmit: () -> Void

        init(text: Binding<String>, onSubmit: @escaping () -> Void) {
            _text = text
            self.onSubmit = onSubmit
        }

        @objc func didChangeText(_ sender: UITextField) {
            text = sender.text ?? ""
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            onSubmit()
            return false
        }
    }
}

private final class PreferredLanguageTextField: UITextField {
    var preferredLanguagePrefixes: [String] = []
    var focusOnAppear = false

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard focusOnAppear, window != nil else { return }
        focusOnAppear = false
        DispatchQueue.main.async { [weak self] in
            self?.becomeFirstResponder()
        }
    }

    override var textInputMode: UITextInputMode? {
        guard !preferredLanguagePrefixes.isEmpty else {
            return super.textInputMode
        }

        for inputMode in UITextInputMode.activeInputModes {
            guard let language = inputMode.primaryLanguage else { continue }
            if preferredLanguagePrefixes.contains(where: { language.hasPrefix($0) || language == $0 }) {
                return inputMode
            }
        }
        return super.textInputMode
    }
}
