import Foundation

enum SharedValidationRules {
    enum Username {
        static let minimumLength = 3
        static let maximumLength = 30
        static let allowedCharacters = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_.-"))

        static func validate(_ value: String) -> [String] {
            var errors: [String] = []
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.count < minimumLength {
                errors.append("Username must be at least \(minimumLength) characters.")
            }
            if trimmed.count > maximumLength {
                errors.append("Username must be at most \(maximumLength) characters.")
            }
            if trimmed.unicodeScalars.contains(where: { !allowedCharacters.contains($0) }) {
                errors.append("Username may only contain letters, numbers, underscores, hyphens, and periods.")
            }
            return errors
        }
    }

    enum DisplayName {
        static let minimumLength = 1
        static let maximumLength = 50

        static func validate(_ value: String) -> [String] {
            var errors: [String] = []
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.count < minimumLength { errors.append("Display name is required.") }
            if trimmed.count > maximumLength { errors.append("Display name must be at most \(maximumLength) characters.") }
            return errors
        }
    }

    enum Email {
        static func validate(_ value: String) -> [String] {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard trimmed.contains("@"), trimmed.contains(".") else {
                return ["Invalid email address."]
            }
            return []
        }
    }

    enum Password {
        static let minimumLength = 8
        static let maximumLength = 128

        static func validate(_ value: String) -> [String] {
            var errors: [String] = []
            if value.count < minimumLength { errors.append("Password must be at least \(minimumLength) characters.") }
            if value.count > maximumLength { errors.append("Password must be at most \(maximumLength) characters.") }
            return errors
        }
    }
}
