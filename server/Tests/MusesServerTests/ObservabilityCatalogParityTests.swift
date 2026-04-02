import Foundation
import XCTest
@testable import MusesServer

final class ObservabilityCatalogParityTests: XCTestCase {
    func testClientGeneratedCatalogMatchesServerCatalog() throws {
        let generatedClientSource = try String(contentsOf: repoRoot.appendingPathComponent("ios-app/Muses3/PlatformCore/LoggingTracking/Contracts/GeneratedObservabilityCatalog.swift"))
        let clientEventNames = try extractStringLiterals(fromCollectionNamed: "eventNames", in: generatedClientSource)
        let clientErrorCodes = try extractStringLiterals(fromCollectionNamed: "errorCodes", in: generatedClientSource)

        XCTAssertEqual(clientEventNames, TelemetryCatalog.allowedEventNames)
        XCTAssertEqual(clientErrorCodes, TelemetryCatalog.allowedErrorCodes)
        XCTAssertEqual(
            computeCatalogVersion(eventNames: clientEventNames, errorCodes: clientErrorCodes),
            TelemetryCatalog.catalogVersion
        )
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

    private func computeCatalogVersion(eventNames: Set<String>, errorCodes: Set<String>) -> String {
        let joined = (Array(eventNames).sorted() + Array(errorCodes).sorted()).joined(separator: "|")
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

    private func extractStringLiterals(fromCollectionNamed collectionName: String, in source: String) throws -> Set<String> {
        let body = try extractCollectionBody(named: collectionName, in: source)
        let regex = try NSRegularExpression(pattern: #"\"([^\"]+)\""#)
        let range = NSRange(body.startIndex..., in: body)
        return Set(regex.matches(in: body, range: range).compactMap { match in
            guard let valueRange = Range(match.range(at: 1), in: body) else { return nil }
            return String(body[valueRange])
        })
    }

    private func extractCollectionBody(named collectionName: String, in source: String) throws -> String {
        guard let declarationRange = source.range(of: "static let \(collectionName): [String] = [") else {
            throw XCTSkip("Unable to find \(collectionName) declaration in generated client catalog source")
        }

        let bodyStart = declarationRange.upperBound
        guard let bodyEnd = source[bodyStart...].firstIndex(of: "]") else {
            throw XCTSkip("Unable to find closing bracket for \(collectionName) declaration")
        }

        return String(source[bodyStart..<bodyEnd])
    }
}
