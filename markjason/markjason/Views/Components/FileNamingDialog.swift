import SwiftUI

struct FileNamingDialog: View {
    @Binding var state: FileNamingDialogState
    let onConfirm: (String) -> Void
    let onCancel: () -> Void

    @FocusState private var isTextFieldFocused: Bool

    private var isCreateMode: Bool {
        if case .create = state.mode { return true }
        return false
    }

    private var documentType: DocumentType {
        switch state.mode {
        case .create(let type):
            return type
        case .rename(_, let currentName):
            return currentName.hasSuffix(".json") ? .json : .markdown
        }
    }

    private var title: String {
        switch state.mode {
        case .create(let type):
            return "Create New \(type == .markdown ? "Markdown" : "JSON") File"
        case .rename:
            return "Rename File"
        }
    }

    private var confirmButtonTitle: String {
        isCreateMode ? "Create" : "Rename"
    }

    private var displayPath: String {
        guard let folderURL = state.folderURL else {
            return "~/Documents"
        }
        let path = folderURL.path
        if let homeDir = FileManager.default.homeDirectoryForCurrentUser.path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
           let decodedHome = homeDir.removingPercentEncoding,
           path.hasPrefix(decodedHome) {
            return "~" + path.dropFirst(decodedHome.count)
        }
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }

    var body: some View {
        VStack(spacing: Theme.largePadding) {
            // File type icon
            fileTypeIcon

            // Title
            Text(title)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(Theme.primaryTextColor)

            // Filename input
            VStack(alignment: .leading, spacing: Theme.smallPadding) {
                HStack(spacing: 0) {
                    TextField("Filename", text: $state.filename)
                        .textFieldStyle(.plain)
                        .font(.system(size: 16, weight: .regular, design: .monospaced))
                        .foregroundColor(Theme.primaryTextColor)
                        .focused($isTextFieldFocused)
                        .onSubmit {
                            confirmAction()
                        }

                    Text(".\(documentType.fileExtension)")
                        .font(.system(size: 16, weight: .regular, design: .monospaced))
                        .foregroundColor(Theme.secondaryTextColor)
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
                    HStack(spacing: Theme.smallPadding) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.system(size: 12))
                        Text(error)
                            .font(.system(size: 12))
                    }
                    .foregroundColor(Theme.errorColor)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .frame(width: 280)

            // Location display
            HStack(spacing: Theme.smallPadding) {
                Image(systemName: "folder.fill")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.secondaryTextColor)
                Text(displayPath)
                    .font(.system(size: 12))
                    .foregroundColor(Theme.secondaryTextColor)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .padding(.vertical, Theme.smallPadding)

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
        .padding(Theme.largePadding * 2)
        .background(
            RoundedRectangle(cornerRadius: Theme.largeRadius)
                .fill(Theme.secondaryBackgroundColor)
        )
        .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isTextFieldFocused = true
            }
        }
        .animation(Theme.quickAnimation, value: state.errorMessage)
    }

    private var fileTypeIcon: some View {
        ZStack {
            Circle()
                .fill((documentType == .markdown ? Theme.markdownColor : Theme.jsonColor).opacity(0.15))
                .frame(width: 72, height: 72)

            Image(systemName: documentType == .markdown ? "doc.text.fill" : "curlybraces")
                .font(.system(size: 32))
                .foregroundColor(documentType == .markdown ? Theme.markdownColor : Theme.jsonColor)
        }
    }

    private func confirmAction() {
        guard !state.filename.isEmpty else { return }
        onConfirm(state.filename)
    }
}

#Preview {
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
    .frame(width: 600, height: 500)
}
