//
//  AppSelectionView.swift
//  LearnChinese
//

import SwiftUI
import FamilyControls

struct AppSelectionView: View {
    @EnvironmentObject private var blocker: AppBlocker
    @State private var showPicker = false
    @State private var draftSelection = FamilyActivitySelection()
    @State private var clearArmed = false

    var body: some View {
        List {
            Section {
                Button {
                    draftSelection = blocker.selection
                    showPicker = true
                } label: {
                    Label("Choose apps & categories", systemImage: "square.grid.2x2")
                }
            }
            .appListRowBackground()

            Section("Currently selected") {
                let appCount = blocker.selection.applicationTokens.count
                let categoryCount = blocker.selection.categoryTokens.count
                let hasSelection = appCount > 0 || categoryCount > 0

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 12) {
                        if hasSelection {
                            Label("\(appCount) app\(appCount == 1 ? "" : "s")", systemImage: "app.badge")
                            if categoryCount > 0 {
                                Label("\(categoryCount) categor\(categoryCount == 1 ? "y" : "ies")", systemImage: "folder")
                            }
                        } else {
                            Text("Nothing selected")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if hasSelection {
                        Button(clearArmed ? "Confirm" : "Clear") {
                            if clearArmed {
                                clearArmed = false
                                blocker.updateSelection(FamilyActivitySelection())
                            } else {
                                clearArmed = true
                            }
                        }
                        .buttonStyle(.borderless)
                        .fontWeight(clearArmed ? .semibold : .regular)
                        .foregroundStyle(.red)
                        .accessibilityLabel(clearArmed ? "Confirm clear" : "Clear")
                        .accessibilityHint(clearArmed ? "Clears every selected app and category." : "Tap again to confirm.")
                    }
                }
            }
            .appListRowBackground()
        }
        .appListChrome()
        .navigationTitle("Apps to block")
        .familyActivityPicker(isPresented: $showPicker, selection: $draftSelection)
        .onChange(of: showPicker) { _, isShowing in
            if !isShowing {
                blocker.updateSelection(draftSelection)
            }
            clearArmed = false
        }
    }
}
