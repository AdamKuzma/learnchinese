//
//  LearnChineseApp.swift
//  LearnChinese
//
//  Created by Adam Kuzma on 6/21/26.
//

import SwiftUI
import SwiftData

@main
struct LearnChineseApp: App {
    // TEST COMMENT: verify this change shows up in GitHub / Cursor.
    @StateObject private var blocker = AppBlocker()
    @StateObject private var otaUpdates = OTAUpdateChecker()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        AppChrome.configure()
        OTAUpdateChecker.configureFirebaseIfPossible()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(blocker)
                .tint(Color.appAccent)
                .foregroundStyle(Color.appForeground)
                .task {
                    Task.detached(priority: .utility) {
                        HSKCatalog.warm()
                    }
                    await blocker.requestAuthorization()
                    blocker.refreshShieldState()
                    await otaUpdates.checkForUpdate()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        blocker.refreshShieldState()
                        Task {
                            await otaUpdates.checkForUpdate()
                        }
                    }
                }
                #if OTA_BUILD
                .alert("New version available", isPresented: $otaUpdates.isPresentingAlert) {
                    Button("Update") {
                        otaUpdates.openUpdate()
                    }
                    Button("Later", role: .cancel) {
                        otaUpdates.dismissAlert()
                    }
                } message: {
                    Text(otaUpdates.alertMessage)
                }
                #endif
        }
        .modelContainer(for: [Flashcard.self, ItemProgress.self, DailyActivity.self, MapJournalEntry.self])
    }
}
