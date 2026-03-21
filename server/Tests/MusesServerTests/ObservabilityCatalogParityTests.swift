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
        XCTAssertEqual(extractCatalogVersionLiteral(from: clientSource), TelemetryCatalog.catalogVersion)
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

    private func extractCatalogVersionLiteral(from source: String) -> String {
        let values = (try? extractMatches(in: source, pattern: #"\"([a-z]+(?:[._][a-z]+)+)\""#)) ?? []
        let errors = (try? extractMatches(in: source, pattern: #"\"([A-Z][A-Z0-9_]+)\""#)) ?? []
        let joined = (Array(values).sorted() + Array(errors).sorted()).joined(separator: "|")
        let offset: UInt64 = 14_695_981_039_346_656_037
        let prime: UInt64 = 1_099_511_628_211
        var hash = offset
        for byte in joined.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* prime
        }
        return String(format: "catalog_%016llx", hash)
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
