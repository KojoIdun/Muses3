import Foundation

public enum LocalPersistenceError: Error {
    case missingRecord(String)
}

public actor LocalDatabaseEngine {
    public struct Configuration: Sendable {
        public let rootDirectoryURL: URL

        public init(rootDirectoryURL: URL) {
            self.rootDirectoryURL = rootDirectoryURL
        }

        public static func `default`() throws -> Configuration {
            let rootURL = try FileManager.default.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
            let directoryURL = rootURL.appendingPathComponent("Muses3/Persistence", isDirectory: true)
            try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
            return Configuration(rootDirectoryURL: directoryURL)
        }
    }

    private let configuration: Configuration
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(configuration: Configuration = try! .default()) throws {
        self.configuration = configuration
        try FileManager.default.createDirectory(at: configuration.rootDirectoryURL, withIntermediateDirectories: true)
    }

    public func writeCollection<Record: Codable>(_ records: [Record], named name: String) throws {
        let url = fileURL(for: name)
        let data = try encoder.encode(records)
        try data.write(to: url, options: .atomic)
    }

    public func readCollection<Record: Codable>(named name: String, as type: Record.Type) throws -> [Record] {
        let url = fileURL(for: name)
        guard FileManager.default.fileExists(atPath: url.path) else {
            return []
        }
        let data = try Data(contentsOf: url)
        return try decoder.decode([Record].self, from: data)
    }

    private func fileURL(for collectionName: String) -> URL {
        configuration.rootDirectoryURL.appendingPathComponent("\(collectionName).json")
    }
}
