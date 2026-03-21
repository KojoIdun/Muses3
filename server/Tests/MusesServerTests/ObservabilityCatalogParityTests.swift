import Foundation
import XCTest
@testable import MusesServer

final class ObservabilityCatalogParityTests: XCTestCase {
    func testClientCatalogMatchesServerCatalog() throws {
        let clientSource = try String(contentsOf: repoRoot.appendingPathComponent("ios-app/Muses3/PlatformCore/LoggingTracking/Contracts/ObservabilityCatalog.swift"))
        let clientEventNames = try extractMatches(in: clientSource, pattern: #"\"([a-z]+(?:[._][a-z]+)+)\""#)
        let clientErrorCodes = try extractMatches(in: clientSource, pattern: #"\"([A-Z][A-Z0-9_]+)\""#)

        XCTAssertEqual(clientEventNames, TelemetryCatalog.allowedEventNames)
        XCTAssertEqual(clientErrorCodes, TelemetryCatalog.allowedErrorCodes)
    }

    func testDocumentationCatalogMatchesServerCatalog() throws {
        let docs = try String(contentsOf: repoRoot.appendingPathComponent("docs/observability-catalog.md"))
        let eventLines = docs
            .components(separatedBy: .newlines)
            .compactMap { line -> String? in
                guard line.hasPrefix("- `"), line.contains(".") else { return nil }
                return line.replacingOccurrences(of: "- `", with: "").replacingOccurrences(of: "`", with: "")
            }

        let docEventNames = Set(eventLines.filter { $0.contains(".") && $0.uppercased() != $0 })
        let docErrorCodes = Set(eventLines.filter { $0.uppercased() == $0 && $0.contains("_") })

        XCTAssertEqual(docEventNames, TelemetryCatalog.allowedEventNames)
        XCTAssertEqual(docErrorCodes, TelemetryCatalog.allowedErrorCodes)
    }

    private var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // MusesServerTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // server
            .deletingLastPathComponent() // repo root
    }

    private func extractMatches(in source: String, pattern: String) throws -> Set<String> {
        let regex = try NSRegularExpression(pattern: pattern)
        let range = NSRange(source.startIndex..., in: source)
        return Set(regex.matches(in: source, range: range).compactMap { match in
            guard let range = Range(match.range(at: 1), in: source) else { return nil }
            return String(source[range])
        })
    }
}
