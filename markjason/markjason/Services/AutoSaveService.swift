import Foundation

enum AutoSaveState {
    case saved
    case saving
    case unsaved
    case disabled

    var displayText: String {
        switch self {
        case .saved:
            return "Saved"
        case .saving:
            return "Saving..."
        case .unsaved:
            return "Unsaved"
        case .disabled:
            return "Auto-save off"
        }
    }

    var iconName: String {
        switch self {
        case .saved:
            return "checkmark.circle.fill"
        case .saving:
            return "arrow.triangle.2.circlepath"
        case .unsaved:
            return "circle"
        case .disabled:
            return "xmark.circle"
        }
    }
}

@Observable
class AutoSaveService {
    var state: AutoSaveState = .saved
    
    /// Use AppSettings.shared.autoSaveEnabled as the single source of truth
    /// to keep auto-save state synchronized across the app
    var isEnabled: Bool {
        get {
            AppSettings.shared.autoSaveEnabled
        }
        set {
            AppSettings.shared.autoSaveEnabled = newValue
            if !newValue {
                state = .disabled
                cancelPendingSave()
            } else {
                // Bug 1 fix: If there's a pending save action (unsaved changes exist),
                // save immediately when auto-save is turned ON
                if saveAction != nil {
                    saveImmediately()
                } else {
                    state = .saved
                }
            }
        }
    }

    private var saveWorkItem: DispatchWorkItem?
    private var saveAction: (() -> Void)?
    private let debounceInterval: TimeInterval

    init(debounceInterval: TimeInterval = Constants.autoSaveDebounceInterval) {
        self.debounceInterval = debounceInterval
        // Initialize state based on current setting
        self.state = AppSettings.shared.autoSaveEnabled ? .saved : .disabled
    }

    func documentDidChange(saveAction: @escaping () -> Void) {
        guard isEnabled else { return }

        self.saveAction = saveAction
        state = .unsaved

        cancelPendingSave()

        let workItem = DispatchWorkItem { [weak self] in
            self?.performSave()
        }

        saveWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + debounceInterval, execute: workItem)
    }

    func saveImmediately() {
        cancelPendingSave()
        performSave()
    }
    
    /// Mark save as successful - call from save closure on success
    func markSaved() {
        state = .saved
    }
    
    /// Mark save as failed - call from save closure on failure
    func markFailed() {
        state = .unsaved
    }

    /// Cancel any pending save work item.
    /// Use resetState when an external reload replaces the document contents.
    func cancelPendingSave(resetState: Bool = false) {
        saveWorkItem?.cancel()
        saveWorkItem = nil
        if resetState {
            state = isEnabled ? .saved : .disabled
            saveAction = nil
        }
    }

    private func performSave() {
        guard let saveAction = saveAction else { return }

        state = .saving

        // Perform the save - caller must call markSaved() or markFailed()
        // Bug 2 fix: Removed blind 0.2s timer that set state to .saved
        // regardless of whether save actually succeeded
        saveAction()
    }

    private func cancelPendingSave() {
        saveWorkItem?.cancel()
        saveWorkItem = nil
    }
}
