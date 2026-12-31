//
//  VillageEntryCard.swift
//  LearnChinese
//
//  The card in Settings that opens the village game.
//

import SwiftUI

struct VillageEntryCard: View {
    /// Read when the card appears, so it shows how far the saved game has got.
    @State private var saved: VillageState?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VillagePixelImage(name: "vg_banner")
                .aspectRatio(2, contentMode: .fit)
                .overlay(alignment: .topLeading) {
                    Text("NEW")
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .foregroundStyle(VillageStyle.parchment)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(VillageStyle.vermilion, in: Capsule())
                        .padding(10)
                }

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("租房记 · A Home on Qingwa Road")
                        .font(.headline)
                        .foregroundStyle(Color.appForeground)
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Text(saved?.introSeen == true ? "Continue" : "Play")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(VillageStyle.parchment)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(VillageStyle.vermilion, in: Capsule())
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .background(Color.appSecondaryBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppChrome.containerCornerRadius, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: AppChrome.containerCornerRadius, style: .continuous))
        .onAppear {
            saved = VillageSave.load()
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private var subtitle: String {
        guard let saved, saved.introSeen else {
            return "Walk around a small Chinese village, talk to the neighbors and rent your first apartment. Ten quests, \(VillageVocabulary.all.count) words."
        }
        if saved.quest > VillageQuests.count {
            return "All ten quests complete · \(saved.learned.count) of \(VillageVocabulary.all.count) words collected."
        }
        return "Quest \(saved.quest) of \(VillageQuests.count) · \(saved.learned.count) of \(VillageVocabulary.all.count) words collected."
    }
}
