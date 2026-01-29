import Foundation

/// AutoSaveService handles TIMING ONLY.
/// The single source of truth for save state is `document.hasUnsavedChanges`.
/// This service just manages debouncing and provides a `isSaving` flag for UI spinners.
@Observable
class AutoSaveService {
    /// Use AppSettings.shared.autoSaveEnabled as the single source of truth
    var isEnabled: Bool {
        get {
            AppSettings.shared.autoSaveEnabled
        }
        set {
            AppSettings.shared.autoSaveEnabled = newValue
            if newValue {
                // Post notification so views can trigger immediate save if there are pending changes
                NotificationCenter.default.post(name: .autoSaveEnabled, object: nil)
            } else {
                cancelPendingSave()
            }
        }
    }
    
    /// True while a save operation is in progress (for spinner UI)
    @ObservationIgnored
    private var _isSaving: Bool = false
    var isSaving: Bool {
        get { _isSaving }
        set { _isSaving = newValue }
    }

    private var saveWorkItem: DispatchWorkItem?
    private var saveAction: (() -> Void)?
    private let debounceInterval: TimeInterval

    init(debounceInterval: TimeInterval = Constants.autoSaveDebounceInterval) {
        self.debounceInterval = debounceInterval
    }

    /// Called when document text changes. Schedules a debounced save if auto-save is enabled.
    func documentDidChange(saveAction: @escaping () -> Void) {
        guard isEnabled else { return }  // Skip if disabled

        self.saveAction = saveAction
        cancelPendingSave()

        let workItem = DispatchWorkItem { [weak self] in
            self?.performSave()
        }

        saveWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + debounceInterval, execute: workItem)
    }

    /// Trigger an immediate save, bypassing debounce
    func saveImmediately() {
        cancelPendingSave()
        performSave()
    }
    
    /// Call after save completes (success or failure) to clear the saving spinner
    func savingComplete() {
        isSaving = false
    }

    /// Cancel any pending save work item.
    /// Use resetState when an external reload replaces the document contents.
    func cancelPendingSave(resetState: Bool = false) {
        saveWorkItem?.cancel()
        saveWorkItem = nil
        if resetState {
            saveAction = nil
            isSaving = false
        }
    }

    private func performSave() {
        guard let saveAction = saveAction else { return }
        isSaving = true
        saveAction()
        // Caller must call savingComplete() after save finishes
    }
}

extension Notification.Name {
    /// Posted when auto-save is toggled ON - views should trigger immediate save if document has unsaved changes
    static let autoSaveEnabled = Notification.Name("autoSaveEnabled")
}
