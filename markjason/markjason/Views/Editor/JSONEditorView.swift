import SwiftUI

struct JSONEditorView: View {
    @Binding var text: String
    let validationResult: JSONValidationResult
    var documentId: UUID?
    var language: String = "json"
    var reloadToken: UUID = UUID()
    var fontSize: CGFloat = AppSettings.defaultEditorFontSize
    var externalChangeReview: ExternalChangeInlineReview? = nil
    
    var initialSmartPasteAction: String? = nil
    var initialSmartPasteChanges: [String]? = nil
    var onSmartPasteShown: (() -> Void)? = nil
    
    @State private var showPasteBanner = false
    @State private var pasteAction = ""
    @State private var pasteChanges: [String]? = nil
    @State private var bannerTimer: Timer?

    var body: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                EditorFindOverlay(text: $text, documentId: documentId) { topInset in
                    SyntaxTextView(
                        text: $text,
                        language: language,
                        reloadToken: reloadToken,
                        fontSize: fontSize,
                        documentId: documentId,
                        additionalTopInset: topInset,
                        externalChangeReview: externalChangeReview
                    )
                    .background(Theme.editorBackgroundColor)
                }

                // Error bar at bottom
                if let error = validationResult.error {
                    ArrowCursorWrapper {
                        errorBar(error)
                    }
                }
            }
            
            // Smart paste banner (overlays at top)
            if showPasteBanner {
                SmartPasteBanner(
                    action: pasteAction,
                    changes: pasteChanges,
                    isVisible: $showPasteBanner
                )
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(100)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .smartJSONPaste)) { notification in
            handleSmartPaste(notification)
        }
        .onAppear {
            if let action = initialSmartPasteAction {
                pasteAction = action
                pasteChanges = initialSmartPasteChanges
                withAnimation(.easeOut(duration: 0.2)) {
                    showPasteBanner = true
                }
                bannerTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: false) { _ in
                    withAnimation(.easeIn(duration: 0.2)) {
                        showPasteBanner = false
                    }
                }
                onSmartPasteShown?()
            }
        }
    }

    private func errorBar(_ error: JSONValidationError) -> some View {
        HStack(spacing: Theme.largePadding) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 24))
                .foregroundColor(Theme.errorColor)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text("JSON Error")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(Theme.primaryTextColor)

                    Text("⌥⌘J")
                        .font(.system(size: 11, weight: .regular, design: .rounded))
                        .foregroundColor(Theme.tertiaryTextColor.opacity(0.7))
                }

                Text(error.displayMessage)
                    .font(.system(size: 13))
                    .foregroundColor(Theme.secondaryTextColor)
            }
            
            if error.line != nil {
                Button("Jump to Error") {
                    jumpToError(error)
                }
                .buttonStyle(JSONErrorButtonStyle())
            }

            Spacer()

            // Keeping the close button for visual parity with EnvSuggestionBanner, 
            // though JSON error banners usually disappear automatically when fixed.
            Button {
                // If we wanted to allow dismissing even when invalid:
                // NotificationCenter.default.post(name: .hideJSONError, object: nil)
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 20))
                    .foregroundColor(Theme.tertiaryTextColor)
            }
            .buttonStyle(.plain)
            .opacity(0) // Keep hidden to maintain exact layout without adding new behavior
        }
        .padding(.horizontal, Theme.largePadding * 1.5)
        .padding(.vertical, Theme.mediumPadding * 1.5)
        .background(Theme.errorColor.opacity(0.15))
        .contentShape(Rectangle())
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private func jumpToError(_ error: JSONValidationError) {
        guard let line = error.line, let docId = documentId else { return }

        NotificationCenter.default.post(
            name: .focusEditor,
            object: docId,
            userInfo: [
                "sourceLine": line,
                "placeCursorAtVisibleStart": true
            ]
        )
    }
    
    private func handleSmartPaste(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let action = userInfo["action"] as? String else { return }
        
        // Cancel any existing timer
        bannerTimer?.invalidate()
        
        // Update banner state
        pasteAction = action
        pasteChanges = userInfo["changes"] as? [String]
        
        // Show banner with animation
        withAnimation(.easeOut(duration: 0.2)) {
            showPasteBanner = true
        }
        
        // Auto-hide after 3 seconds
        bannerTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: false) { _ in
            withAnimation(.easeIn(duration: 0.2)) {
                showPasteBanner = false
            }
        }
    }
}

/// Button style matching EnvButtonStyle but with Error color
struct JSONErrorButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .medium))
            .foregroundColor(.white)
            .padding(.horizontal, Theme.largePadding)
            .padding(.vertical, Theme.mediumPadding)
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .fill(Theme.errorColor)
            )
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

#Preview("Valid JSON") {
    JSONEditorView(
        text: .constant("""
        {
            "name": "markjason",
            "version": "1.0.0",
            "features": [
                "markdown",
                "json"
            ]
        }
        """),
        validationResult: .valid
    )
    .frame(width: 600, height: 400)
}

#Preview("Invalid JSON") {
    JSONEditorView(
        text: .constant("""
        {
            "name": "markjason"
            "version": "1.0.0"
        }
        """),
        validationResult: .invalid(JSONValidationError(
            message: "Expected comma separator",
            line: 3,
            column: 5
        ))
    )
    .frame(width: 600, height: 400)
}
