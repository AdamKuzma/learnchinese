//
//  OTAUpdateChecker.swift
//  LearnChinese
//

import Combine
import Foundation

#if OTA_BUILD
import FirebaseAppDistribution
import FirebaseCore
import UIKit
#endif

@MainActor
final class OTAUpdateChecker: ObservableObject {
    @Published var isPresentingAlert = false
    @Published var alertMessage = ""

    #if OTA_BUILD
    private var downloadURL: URL?
    private var isChecking = false
    private static var didConfigureFirebase = false
    #endif

    static func configureFirebaseIfPossible() {
        #if OTA_BUILD
        guard !didConfigureFirebase else { return }
        guard Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil else {
            return
        }
        if FirebaseApp.app() == nil {
            FirebaseApp.configure()
        }
        didConfigureFirebase = FirebaseApp.app() != nil
        #endif
    }

    func checkForUpdate() async {
        #if OTA_BUILD
        guard Self.didConfigureFirebase, !isChecking, !isPresentingAlert else { return }
        isChecking = true
        defer { isChecking = false }

        do {
            guard let release = try await AppDistribution.appDistribution().checkForUpdate() else {
                return
            }
            downloadURL = release.downloadURL
            alertMessage = "Version \(release.displayVersion) (\(release.buildVersion)) is ready to install."
            isPresentingAlert = true
        } catch {
            // Tester cancelled sign-in, or the update check failed. Keep using the installed build.
        }
        #endif
    }

    func openUpdate() {
        #if OTA_BUILD
        guard let downloadURL else { return }
        UIApplication.shared.open(downloadURL)
        #endif
        isPresentingAlert = false
    }

    func dismissAlert() {
        isPresentingAlert = false
    }
}
