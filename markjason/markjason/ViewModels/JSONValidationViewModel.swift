import Foundation
import Combine

@Observable
class JSONValidationViewModel {
    var validationResult: JSONValidationResult = .valid
    var isValidating: Bool = false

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
            self?.performValidation(jsonString)
        }

        validationWorkItem = workItem
        isValidating = true

        DispatchQueue.main.asyncAfter(deadline: .now() + debounceInterval, execute: workItem)
    }

    func validateImmediately(_ jsonString: String) {
        validationWorkItem?.cancel()
        performValidation(jsonString)
    }

    private func performValidation(_ jsonString: String) {
        let result = JSONValidator.shared.validate(jsonString)

        DispatchQueue.main.async { [weak self] in
            self?.validationResult = result
            self?.isValidating = false
        }
    }

    func formatJSON(_ jsonString: String) -> String? {
        return JSONValidator.shared.format(jsonString)
    }
}
