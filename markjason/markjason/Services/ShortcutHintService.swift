import SwiftUI
import Combine

/// Service to show "Next time, press ⌘X" toasts when user performs mouse actions
/// that have keyboard shortcuts
@Observable
class ShortcutHintService {
    static let shared = ShortcutHintService()
    
    /// Currently visible hint (nil when hidden)
    var currentHint: ShortcutHint?
    
    /// Last shown hints to prevent spam (shortcut -> timestamp)
    private var lastShown: [String: Date] = [:]
    
    /// Global cooldown timestamp
    private var lastAnyHint: Date = .distantPast
    
    /// Cooldown for same hint (seconds)
    private let sameCooldown: TimeInterval = 60
    
    /// Global cooldown between any hints (seconds)
    private let globalCooldown: TimeInterval = 3
    
    /// How long to show the hint (seconds)
    private let displayDuration: TimeInterval = 2.5
    
    private var dismissTask: Task<Void, Never>?
    
    private init() {}
    
    /// Show a hint if not recently shown
    func showHint(shortcut: String, description: String) {
        let now = Date()
        
        // Check global cooldown
        if now.timeIntervalSince(lastAnyHint) < globalCooldown {
            return
        }
        
        // Check same-hint cooldown
        if let lastTime = lastShown[shortcut],
           now.timeIntervalSince(lastTime) < sameCooldown {
            return
        }
        
        // Show the hint
        lastShown[shortcut] = now
        lastAnyHint = now
        
        withAnimation(.easeOut(duration: 0.15)) {
            currentHint = ShortcutHint(shortcut: shortcut, description: description)
        }
        
        // Schedule dismissal
        dismissTask?.cancel()
        dismissTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(displayDuration))
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.15)) {
                currentHint = nil
            }
        }
    }
    
    /// Manually dismiss current hint
    func dismiss() {
        dismissTask?.cancel()
        withAnimation(.easeIn(duration: 0.15)) {
            currentHint = nil
        }
    }
}

struct ShortcutHint: Equatable {
    let shortcut: String
    let description: String
}
