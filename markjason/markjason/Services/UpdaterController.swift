import Foundation
import SwiftUI
import Sparkle

// MARK: - View Model for menu item state
/// Publishes when new updates can be checked by the user
/// This properly disables the menu item during update checks
final class CheckForUpdatesViewModel: ObservableObject {
    @Published var canCheckForUpdates = false
    
    init(updater: SPUUpdater) {
        updater.publisher(for: \.canCheckForUpdates)
            .assign(to: &$canCheckForUpdates)
    }
}

// MARK: - Check for Updates Menu View
/// SwiftUI view for the "Check for Updates…" menu item
/// Note: This intermediate view is necessary for the disabled state to work properly
/// See: https://sparkle-project.org/documentation/programmatic-setup
struct CheckForUpdatesView: View {
    @ObservedObject private var checkForUpdatesViewModel: CheckForUpdatesViewModel
    private let updater: SPUUpdater
    
    init(updater: SPUUpdater) {
        self.updater = updater
        self.checkForUpdatesViewModel = CheckForUpdatesViewModel(updater: updater)
    }
    
    var body: some View {
        Button("Check for Updates…", action: updater.checkForUpdates)
            .disabled(!checkForUpdatesViewModel.canCheckForUpdates)
    }
}

// MARK: - Updater Controller
/// Main controller for Sparkle auto-updates
final class UpdaterController {
    let updaterController: SPUStandardUpdaterController
    
    var updater: SPUUpdater {
        updaterController.updater
    }
    
    init() {
        // If you want to start the updater manually, pass false to startingUpdater
        // and call .startUpdater() later
        updaterController = SPUStandardUpdaterController(
            startingUpdater: true,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )
    }
}
