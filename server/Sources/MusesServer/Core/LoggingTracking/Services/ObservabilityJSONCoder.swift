import Foundation

enum ObservabilityJSONCoder {
    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    static func encode(_ value: some Encodable) throws -> String {
        let data = try encoder.encode(value)
        guard let string = String(data: data, encoding: .utf8) else {
            throw ObservabilityEncodingError.invalidUTF8
        }
        return string
    }
}

enum ObservabilityEncodingError: Error {
    case invalidUTF8
}
