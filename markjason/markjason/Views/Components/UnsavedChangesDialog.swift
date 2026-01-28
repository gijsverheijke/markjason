import SwiftUI

/// State for the unsaved changes confirmation dialog
struct UnsavedChangesDialogState {
    var isPresented: Bool = false
    var documentId: UUID?
    var documentName: String = ""
    
    mutating func reset() {
        isPresented = false
        documentId = nil
        documentName = ""
    }
}

/// Dialog shown when closing a document with unsaved changes (auto-save OFF)
struct UnsavedChangesDialog: View {
    @Binding var state: UnsavedChangesDialogState
    let onSave: () -> Void
    let onDontSave: () -> Void
    let onCancel: () -> Void
    
    var body: some View {
        VStack(spacing: Theme.largePadding) {
            // Warning icon
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 40))
                .foregroundColor(Theme.warningColor)
            
            // Title
            Text("Unsaved Changes")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(Theme.primaryTextColor)
            
            // Message
            VStack(spacing: Theme.smallPadding) {
                Text("Do you want to save changes to")
                    .font(.system(size: 14))
                    .foregroundColor(Theme.secondaryTextColor)
                
                Text(state.documentName)
                    .font(.system(size: 14, weight: .medium, design: .monospaced))
                    .foregroundColor(Theme.primaryTextColor)
                    .padding(.horizontal, Theme.mediumPadding)
                    .padding(.vertical, Theme.smallPadding)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.smallRadius)
                            .fill(Theme.tertiaryBackgroundColor)
                    )
                
                Text("before closing?")
                    .font(.system(size: 14))
                    .foregroundColor(Theme.secondaryTextColor)
            }
            .multilineTextAlignment(.center)
            
            // Buttons
            HStack(spacing: Theme.mediumPadding) {
                Button("Don't Save") {
                    onDontSave()
                }
                .buttonStyle(DestructiveButtonStyle())
                .keyboardShortcut("d", modifiers: .command)
                
                Button("Cancel") {
                    onCancel()
                }
                .buttonStyle(SecondaryButtonStyle())
                .keyboardShortcut(.escape, modifiers: [])
                
                Button("Save") {
                    onSave()
                }
                .buttonStyle(PrimaryButtonStyle())
                .keyboardShortcut(.return, modifiers: [])
            }
        }
        .padding(Theme.largePadding * 1.5)
        .frame(minWidth: 340)
        .background(Theme.secondaryBackgroundColor)
    }
}

/// Destructive button style - for "Don't Save" action
struct DestructiveButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .medium))
            .foregroundColor(Theme.errorColor)
            .padding(.horizontal, Theme.largePadding)
            .padding(.vertical, Theme.mediumPadding)
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .stroke(Theme.errorColor.opacity(0.5), lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

#Preview {
    ZStack {
        Theme.backgroundColor
            .ignoresSafeArea()
        
        UnsavedChangesDialog(
            state: .constant(UnsavedChangesDialogState(
                isPresented: true,
                documentId: UUID(),
                documentName: "my-document.md"
            )),
            onSave: {},
            onDontSave: {},
            onCancel: {}
        )
    }
    .frame(width: 500, height: 400)
}
