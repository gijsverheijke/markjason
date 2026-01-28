import SwiftUI

/// Inline row for creating a new folder with text field and confirm/cancel buttons
struct FolderCreationRowView: View {
    @Binding var folderName: String
    var errorMessage: String?
    var onConfirm: () -> Void
    var onCancel: () -> Void
    
    @FocusState private var isFocused: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: Theme.smallPadding) {
                // Folder icon
                Image(systemName: "folder.badge.plus")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Theme.accentColor)
                    .frame(width: 16)
                
                // Text field for folder name
                TextField("Folder name", text: $folderName)
                    .textFieldStyle(.plain)
                    .font(Theme.sidebarFont)
                    .foregroundColor(Theme.primaryTextColor)
                    .focused($isFocused)
                    .onSubmit {
                        onConfirm()
                    }
                
                // Confirm button
                Button {
                    onConfirm()
                } label: {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(Theme.successColor)
                }
                .buttonStyle(.plain)
                .help("Create folder (Enter)")
                
                // Cancel button
                Button {
                    onCancel()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(Theme.errorColor)
                }
                .buttonStyle(.plain)
                .help("Cancel (Escape)")
            }
            .padding(.vertical, 6)
            .padding(.horizontal, Theme.smallPadding)
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .fill(Theme.secondaryBackgroundColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .stroke(errorMessage != nil ? Theme.errorColor.opacity(0.5) : Theme.accentColor.opacity(0.3), lineWidth: 1)
            )
            
            // Error message display
            if let error = errorMessage {
                HStack(spacing: 4) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 10))
                    Text(error)
                        .font(.system(size: 11))
                }
                .foregroundColor(Theme.errorColor)
                .padding(.leading, Theme.smallPadding + 16 + Theme.smallPadding)
            }
        }
        .onAppear {
            // Focus the text field when the view appears
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isFocused = true
            }
        }
        .onExitCommand {
            // Handle Escape key
            onCancel()
        }
    }
}

#Preview {
    VStack(spacing: 20) {
        FolderCreationRowView(
            folderName: .constant("New Folder"),
            errorMessage: nil,
            onConfirm: {},
            onCancel: {}
        )
        
        FolderCreationRowView(
            folderName: .constant(""),
            errorMessage: "Folder name cannot be empty",
            onConfirm: {},
            onCancel: {}
        )
        
        FolderCreationRowView(
            folderName: .constant("existing"),
            errorMessage: "A folder with this name already exists",
            onConfirm: {},
            onCancel: {}
        )
    }
    .padding()
    .frame(width: 260)
    .background(Theme.sidebarBackgroundColor)
}
