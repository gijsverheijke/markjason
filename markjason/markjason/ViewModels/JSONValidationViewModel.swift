import Foundation

@Observable
class JSONValidationViewModel {
    var validationResult: JSONValidationResult = .valid
    var isValidating: Bool = false
    var documentType: DocumentType = .json

    private var validationWorkItem: DispatchWorkItem?
    private let debounceInterval: TimeInterval

    init(debounceInterval: TimeInterval = Constants.validationDebounceInterval) {
        self.debounceInterval = debounceInterval
    }

    var isValid: Bool {
        validationResult.isValid
    }

    var errorMessage: String? {
        validationResult.error?.displayMessage
    }

    var errorLine: Int? {
        validationResult.error?.line
    }

    func validate(_ jsonString: String) {
        validationWorkItem?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            self?.performValidationAsync(jsonString)
        }

        validationWorkItem = workItem
        isValidating = true

        DispatchQueue.main.asyncAfter(deadline: .now() + debounceInterval, execute: workItem)
    }

    func validateImmediately(_ jsonString: String) {
        validationWorkItem?.cancel()
        // Run async to not block tab switch
        performValidationAsync(jsonString)
    }

    private func performValidationAsync(_ jsonString: String) {
        isValidating = true
        let textCopy = jsonString
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            let result = JSONValidator.shared.validate(textCopy, documentType: self.documentType)
            DispatchQueue.main.async {
                self.validationResult = result
                self.isValidating = false
            }
        }
    }

    private func performValidation(_ jsonString: String) {
        let docType = documentType
        let result = JSONValidator.shared.validate(jsonString, documentType: docType)

        DispatchQueue.main.async { [weak self] in
            self?.validationResult = result
            self?.isValidating = false
        }
    }

    func formatJSON(_ jsonString: String) -> String? {
        return JSONValidator.shared.format(jsonString, documentType: documentType)
    }
}
