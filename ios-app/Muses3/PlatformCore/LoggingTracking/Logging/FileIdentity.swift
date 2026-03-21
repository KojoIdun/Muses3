import Foundation

public nonisolated struct FileIdentity: Codable, Sendable, Hashable {
    public let file: String
    public let function: String
    public let line: Int

    public init(file: String = #fileID, function: String = #function, line: Int = #line) {
        self.file = file
        self.function = function
        self.line = line
    }
}
