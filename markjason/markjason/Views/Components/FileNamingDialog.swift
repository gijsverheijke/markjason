import SwiftUI
import AppKit

struct FileNamingDialog: View {
    @Binding var state: FileNamingDialogState
    let onConfirm: (String) -> Void
    let onCancel: () -> Void

    @FocusState private var isTextFieldFocused: Bool
    @State private var selectedType: DocumentType = .markdown

    private var isCreateMode: Bool {
        if case .create = state.mode { return true }
        return false
    }

    private var documentType: DocumentType {
        selectedType
    }

    private var filenameSuffix: String? {
        documentType.usesFullFilenameInNamingUI ? nil : ".\(documentType.fileExtension)"
    }

    private var filenamePlaceholder: String {
        switch documentType {
        case .env:
            return ".env.local"
        case .text:
            return "filename.txt"
        default:
            return "filename"
        }
    }

    private var title: String {
        isCreateMode ? "New File" : "Rename"
    }

    private var typeIcon: String {
        switch documentType {
        case .markdown: return "#"
        case .json, .jsonc: return "{}"
        case .env: return "$"
        case .text: return "T"
        }
    }

    private var typeColor: Color {
        switch documentType {
        case .markdown: return Color(hex: "3b82f6")  // Blue
        case .json, .jsonc: return Color(hex: "f59e0b")      // Orange
        case .env: return Color(hex: "a78bfa")       // Purple
        case .text: return Theme.textColor           // Sage
        }
    }

    private var confirmButtonTitle: String {
        if !isCreateMode && willMoveFile {
            return "Rename & Move"
        }
        return isCreateMode ? "Create" : "Rename"
    }

    private var currentFolderURL: URL {
        state.folderURL ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
    }

    private var targetFolderURL: URL {
        state.targetFolderURL ?? currentFolderURL
    }

    private var willMoveFile: Bool {
        !isCreateMode && state.targetFolderURL != nil && state.targetFolderURL != state.folderURL
    }

    private var displayPath: String {
        formatPath(targetFolderURL)
    }

    private func formatPath(_ url: URL) -> String {
        let path = url.path
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }

    var body: some View {
        VStack(spacing: Theme.largePadding) {
            // Title with dynamic type icon
            HStack(spacing: Theme.smallPadding) {
                Text(typeIcon)
                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                    .foregroundColor(typeColor)
                Text(title)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(Theme.primaryTextColor)
            }
            .animation(Theme.quickAnimation, value: selectedType)

            // File type picker
            fileTypePicker

            // Filename input
            VStack(alignment: .leading, spacing: Theme.smallPadding) {
                HStack(spacing: 0) {
                    TextField(filenamePlaceholder, text: $state.filename)
                        .textFieldStyle(.plain)
                        .font(.system(size: 15, weight: .regular, design: .monospaced))
                        .foregroundColor(Theme.primaryTextColor)
                        .focused($isTextFieldFocused)
                        .onSubmit {
                            confirmAction()
                        }

                    if let filenameSuffix {
                        Text(filenameSuffix)
                            .font(.system(size: 15, weight: .regular, design: .monospaced))
                            .foregroundColor(typeColor)
                    }
                }
                .padding(.horizontal, Theme.mediumPadding)
                .padding(.vertical, Theme.mediumPadding)
                .background(
                    RoundedRectangle(cornerRadius: Theme.smallRadius)
                        .fill(Theme.editorBackgroundColor)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.smallRadius)
                        .stroke(state.errorMessage != nil ? Theme.errorColor : Theme.borderColor, lineWidth: 1)
                )

                // Error message
                if let error = state.errorMessage {
                    Text(error)
                        .font(.system(size: 11))
                        .foregroundColor(Theme.errorColor)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .frame(width: 280)

            // Location picker section
            VStack(alignment: .leading, spacing: Theme.smallPadding) {
                // Current location display
                HStack(spacing: Theme.smallPadding) {
                    Image(systemName: "folder")
                        .font(.system(size: 11))
                        .foregroundColor(willMoveFile ? Theme.accentColor : Theme.tertiaryTextColor)
                    Text(displayPath)
                        .font(.system(size: 11))
                        .foregroundColor(willMoveFile ? Theme.accentColor : Theme.tertiaryTextColor)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    
                    if willMoveFile {
                        Text("(moving)")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(Theme.accentColor)
                    }
                }

                // Location action buttons
                HStack(spacing: Theme.smallPadding) {
                    // Choose folder button (available in both create and rename modes)
                    ChooseFolderButton(
                        label: isCreateMode ? "Change..." : "Choose folder...",
                        action: chooseFolder
                    )
                    .keyboardShortcut("g", modifiers: [.command, .shift])

                    Text("⌘⇧G")
                        .font(.system(size: 11, weight: .regular, design: .rounded))
                        .foregroundColor(Theme.tertiaryTextColor.opacity(0.7))

                    // Reset to original location if changed (rename mode only)
                    if willMoveFile {
                        Button {
                            withAnimation(Theme.quickAnimation) {
                                state.targetFolderURL = nil
                            }
                        } label: {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(size: 10))
                                .foregroundColor(Theme.tertiaryTextColor)
                                .padding(5)
                                .background(
                                    RoundedRectangle(cornerRadius: Theme.smallRadius)
                                        .fill(Theme.tertiaryBackgroundColor)
                                )
                        }
                        .buttonStyle(.plain)
                        .help("Reset to original location")
                    }
                }
            }
            .frame(width: 280, alignment: .leading)

            // Buttons
            HStack(spacing: Theme.mediumPadding) {
                CancelButton(action: onCancel)
                    .keyboardShortcut(.escape, modifiers: [])

                Button(confirmButtonTitle) {
                    confirmAction()
                }
                .buttonStyle(PrimaryButtonStyle())
                .keyboardShortcut(.return, modifiers: [])
                .disabled(state.filename.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(Theme.largePadding * 1.5)
        .frame(minWidth: 340)
        .background(Theme.secondaryBackgroundColor)
        .onAppear {
            // Initialize selected type from state
            switch state.mode {
            case .create(let type):
                selectedType = type
            case .rename:
                selectedType = state.selectedType ?? .markdown
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isTextFieldFocused = true
            }
        }
        .onChange(of: selectedType) { oldType, newType in
            state.filename = migratedFilenameInput(from: oldType, to: newType, currentInput: state.filename)
            refreshValidationMessage()
            // Update the state when type changes
            if isCreateMode {
                state.mode = .create(type: newType)
            }
            // Always update selectedType so DocumentManager can access it
            state.selectedType = newType
        }
        .onChange(of: state.filename) { _, _ in
            refreshValidationMessage()
        }
        .animation(Theme.quickAnimation, value: state.errorMessage)
        .animation(Theme.quickAnimation, value: willMoveFile)
    }

    private var fileTypePicker: some View {
        HStack(spacing: 0) {
            TypePickerButton(type: .markdown, label: ".md", isSelected: selectedType == .markdown) {
                withAnimation(Theme.quickAnimation) {
                    selectedType = .markdown
                }
            }
            TypePickerButton(type: .json, label: ".json", isSelected: selectedType == .json) {
                withAnimation(Theme.quickAnimation) {
                    selectedType = .json
                }
            }
            TypePickerButton(type: .env, label: ".env", isSelected: selectedType == .env) {
                withAnimation(Theme.quickAnimation) {
                    selectedType = .env
                }
            }
            TypePickerButton(type: .text, label: ".txt", isSelected: selectedType == .text) {
                withAnimation(Theme.quickAnimation) {
                    selectedType = .text
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .fill(Theme.editorBackgroundColor)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .stroke(Theme.borderColor, lineWidth: 1)
        )
    }

    private func confirmAction() {
        guard !state.filename.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        onConfirm(state.filename)
    }

    private func refreshValidationMessage() {
        state.errorMessage = documentType.validateNamingInput(state.filename)
    }

    private func migratedFilenameInput(from oldType: DocumentType, to newType: DocumentType, currentInput: String) -> String {
        let trimmed = currentInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard oldType != newType else { return currentInput }
        guard !trimmed.isEmpty else { return newType.defaultNamingInput }

        if trimmed == oldType.defaultNamingInput {
            return newType.defaultNamingInput
        }

        if oldType.usesFullFilenameInNamingUI == newType.usesFullFilenameInNamingUI {
            return currentInput
        }

        if newType.usesFullFilenameInNamingUI {
            return newType.resolvedFilename(from: trimmed)
        }

        let basename = URL(fileURLWithPath: trimmed).deletingPathExtension().lastPathComponent
        if basename.isEmpty || basename.hasPrefix(".") {
            return newType.defaultNamingInput
        }
        return basename
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = "Choose"
        panel.message = "Select a folder for the file"
        panel.directoryURL = targetFolderURL

        if panel.runModal() == .OK, let url = panel.url {
            withAnimation(Theme.quickAnimation) {
                state.targetFolderURL = url
            }
        }
    }
}

// MARK: - Cancel Button with Hover Effect

private struct CancelButton: View {
    let action: () -> Void
    
    @State private var isHovering = false
    
    var body: some View {
        Button(action: action) {
            Text("Cancel")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(isHovering ? Theme.primaryTextColor : Theme.secondaryTextColor)
                .padding(.horizontal, Theme.largePadding)
                .padding(.vertical, Theme.mediumPadding)
                .background(
                    RoundedRectangle(cornerRadius: Theme.smallRadius)
                        .fill(isHovering ? Theme.tertiaryBackgroundColor : Color.clear)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.smallRadius)
                        .stroke(Theme.borderColor, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(Theme.quickAnimation) {
                isHovering = hovering
            }
        }
    }
}

// MARK: - Type Picker Button with Apollo Glow

private struct TypePickerButton: View {
    let type: DocumentType
    let label: String
    let isSelected: Bool
    let action: () -> Void
    
    @State private var isHovering = false
    
    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 12, weight: isSelected ? .semibold : .regular, design: .monospaced))
                .foregroundColor(textColor)
                .padding(.horizontal, Theme.mediumPadding)
                .padding(.vertical, Theme.smallPadding)
                .background(
                    RoundedRectangle(cornerRadius: Theme.smallRadius - 1)
                        .fill(backgroundColor)
                )
                .apolloGlow(isLit: isSelected)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(Theme.quickAnimation) {
                isHovering = hovering
            }
        }
    }
    
    private var textColor: Color {
        if isSelected {
            return Theme.backgroundColor  // Dark text on LED gradient
        } else if isHovering {
            return Theme.secondaryTextColor
        } else {
            return Theme.tertiaryTextColor
        }
    }
    
    private var backgroundColor: AnyShapeStyle {
        if isSelected {
            return AnyShapeStyle(Theme.ledGradient())
        } else if isHovering {
            return AnyShapeStyle(Theme.tertiaryBackgroundColor)
        } else {
            return AnyShapeStyle(Color.clear)
        }
    }
}

// MARK: - Choose Folder Button with Hover Effect

private struct ChooseFolderButton: View {
    let label: String
    let action: () -> Void
    
    @State private var isHovering = false
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: "folder")
                    .font(.system(size: 10))
                Text(label)
                    .font(.system(size: 11))
            }
            .foregroundColor(isHovering ? Theme.primaryTextColor : Theme.secondaryTextColor)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .fill(Theme.tertiaryBackgroundColor)
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(Theme.quickAnimation) {
                isHovering = hovering
            }
        }
    }
}

#Preview("Create Mode") {
    FileNamingDialog(
        state: .constant(FileNamingDialogState(
            isPresented: true,
            mode: .create(type: .markdown),
            filename: "MyDocument",
            folderURL: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Documents/my-project")
        )),
        onConfirm: { _ in },
        onCancel: {}
    )
}

#Preview("Rename Mode") {
    FileNamingDialog(
        state: .constant(FileNamingDialogState(
            isPresented: true,
            mode: .rename(documentId: UUID(), currentName: "notes.md"),
            filename: "notes",
            folderURL: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Containers")
        )),
        onConfirm: { _ in },
        onCancel: {}
    )
}
