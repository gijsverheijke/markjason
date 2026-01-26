import Foundation

enum FileNamingMode: Equatable {
    case create(type: DocumentType)
    case rename(documentId: UUID, currentName: String)

    static func == (lhs: FileNamingMode, rhs: FileNamingMode) -> Bool {
        switch (lhs, rhs) {
        case (.create(let t1), .create(let t2)):
            return t1 == t2
        case (.rename(let id1, let name1), .rename(let id2, let name2)):
            return id1 == id2 && name1 == name2
        default:
            return false
        }
    }
}

struct FileNamingDialogState {
    var isPresented: Bool = false
    var mode: FileNamingMode = .create(type: .markdown)
    var filename: String = ""
    var errorMessage: String? = nil
    var folderURL: URL? = nil  // Original folder (for display/comparison)
    var targetFolderURL: URL? = nil  // Where to save/move the file
    var selectedType: DocumentType? = nil

    mutating func reset() {
        isPresented = false
        filename = ""
        errorMessage = nil
        selectedType = nil
        targetFolderURL = nil
    }
}
