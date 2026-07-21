import SwiftUI
import UniformTypeIdentifiers

struct MarkjasonDocument: FileDocument {
    var text: String
    var documentType: DocumentType

    static var readableContentTypes: [UTType] {
        [
            .json,
            UTType(filenameExtension: "md") ?? .plainText,
            UTType(filenameExtension: "markdown") ?? .plainText,
            .plainText,
            .sourceCode
        ]
    }

    static var writableContentTypes: [UTType] {
        readableContentTypes
    }

    init(text: String = "", documentType: DocumentType = .markdown) {
        self.text = text
        self.documentType = documentType
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents,
              let string = String(data: data, encoding: .utf8)
        else {
            throw CocoaError(.fileReadCorruptFile)
        }

        text = string
        documentType = DocumentType.from(utType: configuration.contentType)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let data = text.data(using: .utf8) ?? Data()
        return FileWrapper(regularFileWithContents: data)
    }
}
