import SwiftUI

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
        if isCreateMode {
            return selectedType
        }
        switch state.mode {
        case .create(let type):
            return type
        case .rename(_, let currentName):
            return currentName.hasSuffix(".json") ? .json : .markdown
        }
    }

    private var title: String {
        isCreateMode ? "New File" : "Rename"
    }

    private var confirmButtonTitle: String {
        isCreateMode ? "Create" : "Rename"
    }

    private var displayPath: String {
        guard let folderURL = state.folderURL else {
            return "~/Documents"
        }
        let path = folderURL.path
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }

    var body: some View {
        VStack(spacing: Theme.largePadding) {
            // Title with logo accent
            HStack(spacing: Theme.smallPadding) {
                Text("#")
                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                    .foregroundColor(Color(hex: "22c55e"))
                Text(title)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(Theme.primaryTextColor)
            }

            // File type picker (only in create mode)
            if isCreateMode {
                fileTypePicker
            }

            // Filename input
            VStack(alignment: .leading, spacing: Theme.smallPadding) {
                HStack(spacing: 0) {
                    TextField("filename", text: $state.filename)
                        .textFieldStyle(.plain)
                        .font(.system(size: 15, weight: .regular, design: .monospaced))
                        .foregroundColor(Theme.primaryTextColor)
                        .focused($isTextFieldFocused)
                        .onSubmit {
                            confirmAction()
                        }

                    Text(".\(documentType.fileExtension)")
                        .font(.system(size: 15, weight: .regular, design: .monospaced))
                        .foregroundColor(Theme.tertiaryTextColor)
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
            .frame(width: 260)

            // Location display
            HStack(spacing: Theme.smallPadding) {
                Image(systemName: "folder")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.tertiaryTextColor)
                Text(displayPath)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.tertiaryTextColor)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            // Buttons
            HStack(spacing: Theme.mediumPadding) {
                Button("Cancel") {
                    onCancel()
                }
                .buttonStyle(SecondaryButtonStyle())
                .keyboardShortcut(.escape, modifiers: [])

                Button(confirmButtonTitle) {
                    confirmAction()
                }
                .buttonStyle(PrimaryButtonStyle())
                .keyboardShortcut(.return, modifiers: [])
                .disabled(state.filename.isEmpty)
            }
        }
        .padding(Theme.largePadding * 1.5)
        .background(
            RoundedRectangle(cornerRadius: Theme.mediumRadius)
                .fill(Theme.secondaryBackgroundColor)
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.mediumRadius)
                        .stroke(Theme.borderColor, lineWidth: 1)
                )
        )
        .shadow(color: .black.opacity(0.4), radius: 30, x: 0, y: 15)
        .onAppear {
            // Initialize selected type from state
            if case .create(let type) = state.mode {
                selectedType = type
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isTextFieldFocused = true
            }
        }
        .onChange(of: selectedType) { _, newType in
            // Update the state mode when type changes
            if isCreateMode {
                state.mode = .create(type: newType)
            }
        }
        .animation(Theme.quickAnimation, value: state.errorMessage)
    }

    private var fileTypePicker: some View {
        HStack(spacing: 0) {
            typeButton(type: .markdown, label: ".md")
            typeButton(type: .json, label: ".json")
            typeButton(type: .env, label: ".env")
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

    private func typeButton(type: DocumentType, label: String) -> some View {
        Button {
            withAnimation(Theme.quickAnimation) {
                selectedType = type
            }
        } label: {
            Text(label)
                .font(.system(size: 12, weight: selectedType == type ? .semibold : .regular, design: .monospaced))
                .foregroundColor(selectedType == type ? Theme.primaryTextColor : Theme.tertiaryTextColor)
                .padding(.horizontal, Theme.mediumPadding)
                .padding(.vertical, Theme.smallPadding)
                .background(
                    RoundedRectangle(cornerRadius: Theme.smallRadius - 1)
                        .fill(selectedType == type ? Theme.tertiaryBackgroundColor : Color.clear)
                )
        }
        .buttonStyle(.plain)
    }

    private func confirmAction() {
        guard !state.filename.isEmpty else { return }
        onConfirm(state.filename)
    }
}

#Preview("Create Mode") {
    ZStack {
        Color.black.opacity(0.5)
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
    .frame(width: 500, height: 400)
}

#Preview("Rename Mode") {
    ZStack {
        Color.black.opacity(0.5)
        FileNamingDialog(
            state: .constant(FileNamingDialogState(
                isPresented: true,
                mode: .rename(documentId: UUID(), currentName: "notes.md"),
                filename: "notes",
                folderURL: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Documents")
            )),
            onConfirm: { _ in },
            onCancel: {}
        )
    }
    .frame(width: 500, height: 400)
}
