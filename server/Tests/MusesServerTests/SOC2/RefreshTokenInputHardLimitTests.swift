import Foundation
import XCTest
import Vapor
@testable import MusesServer

final class RefreshTokenInputHardLimitTests: XCTestCase {
    private let hardLimit = 4096

    func testParseRejectsInputsAboveHardLimitBeforeNormalization() {
        let oversized = String(repeating: "a", count: hardLimit + 1)
        XCTAssertNil(TokenGenerator.parseRefreshToken(oversized))
    }

    func testParseRejectsOversizedWhitespaceOnlyInput() {
        let oversizedWhitespace = String(repeating: " ", count: hardLimit + 1)
        XCTAssertNil(TokenGenerator.parseRefreshToken(oversizedWhitespace))
    }

    func testHashRejectsInputsAboveHardLimitWithFormatInvalid() {
        let oversized = String(repeating: "a", count: hardLimit + 1)

        XCTAssertThrowsError(try TokenGenerator.hashRefreshToken(oversized)) { error in
            guard let abort = error as? Abort else {
                return XCTFail("Expected Abort for oversized input")
            }
            XCTAssertEqual(abort.status, .badRequest)
            XCTAssertEqual(abort.reason, "Refresh token format is invalid")
        }
    }

    func testHashRejectsOversizedWhitespaceInputWithFormatInvalid() {
        let oversized = String(repeating: "\t", count: hardLimit + 5)

        XCTAssertThrowsError(try TokenGenerator.hashRefreshToken(oversized)) { error in
            guard let abort = error as? Abort else {
                return XCTFail("Expected Abort for oversized whitespace")
            }
            XCTAssertEqual(abort.status, .badRequest)
            XCTAssertEqual(abort.reason, "Refresh token format is invalid")
        }
    }

    func testVerifyReturnsFalseForInputsAboveHardLimit() throws {
        let valid = TokenGenerator.issueRefreshToken()
        let hash = try TokenGenerator.hashRefreshToken(valid)

        let oversized = String(repeating: "a", count: hardLimit + 1)
        XCTAssertFalse(try TokenGenerator.verifyRefreshToken(oversized, matches: hash))
    }

    func testLookupHashReturnsNilForInputsAboveHardLimit() {
        let oversized = String(repeating: "a", count: hardLimit + 50)
        XCTAssertNil(TokenGenerator.lookupHash(forRefreshToken: oversized))
    }

    func testBoundaryAtHardLimitStillFallsThroughToFormatValidation() {
        let atLimit = String(repeating: "a", count: hardLimit)

        XCTAssertNil(TokenGenerator.parseRefreshToken(atLimit))
        XCTAssertNil(TokenGenerator.lookupHash(forRefreshToken: atLimit))
        XCTAssertThrowsError(try TokenGenerator.hashRefreshToken(atLimit))
    }

    func testBoundaryAtHardLimitWithWhitespaceAndCanonicalTokenBehavesAsExpected() throws {
        let token = TokenGenerator.issueRefreshToken()
        XCTAssertEqual(token.count, 49)

        let leftPad = String(repeating: " ", count: hardLimit - token.count)
        let candidate = leftPad + token
        XCTAssertEqual(candidate.utf8.count, hardLimit)

        // Under hard limit, parse should normalize, then validate canonical token.
        let parsed = TokenGenerator.parseRefreshToken(candidate)
        XCTAssertNotNil(parsed)
        XCTAssertEqual(parsed?.raw, token)

        let hash = try TokenGenerator.hashRefreshToken(candidate)
        XCTAssertTrue(try TokenGenerator.verifyRefreshToken(token, matches: hash))
    }

    func testHardLimitGuardConsistentAcrossAPIsForCorpus() throws {
        let valid = TokenGenerator.issueRefreshToken()
        let validHash = try TokenGenerator.hashRefreshToken(valid)

        let corpus = [
            String(repeating: "a", count: hardLimit + 1),
            String(repeating: " ", count: hardLimit + 1),
            String(repeating: "\n", count: hardLimit + 3),
            "rt_v1." + String(repeating: "a", count: hardLimit),
            String(repeating: "x", count: hardLimit + 200)
        ]

        for item in corpus {
            XCTAssertNil(TokenGenerator.parseRefreshToken(item))
            XCTAssertNil(TokenGenerator.lookupHash(forRefreshToken: item))
            XCTAssertFalse(try TokenGenerator.verifyRefreshToken(item, matches: validHash))
            XCTAssertThrowsError(try TokenGenerator.hashRefreshToken(item))
        }
    }

    func testCanonicalTokenNotImpactedByHardLimit() throws {
        for _ in 0..<80 {
            let token = TokenGenerator.issueRefreshToken()
            XCTAssertLessThan(token.utf8.count, hardLimit)

            let parsed = TokenGenerator.parseRefreshToken(token)
            XCTAssertNotNil(parsed)
            XCTAssertEqual(parsed?.raw, token)

            let hash = try TokenGenerator.hashRefreshToken(token)
            XCTAssertTrue(try TokenGenerator.verifyRefreshToken(token, matches: hash))
            XCTAssertNotNil(TokenGenerator.lookupHash(forRefreshToken: token))
        }
    }

    func testPaddedCanonicalTokenBelowHardLimitStillSupported() throws {
        let token = TokenGenerator.issueRefreshToken()
        let padded = "\n\t  \(token)  \r\n"
        XCTAssertLessThan(padded.utf8.count, hardLimit)

        let parsed = TokenGenerator.parseRefreshToken(padded)
        XCTAssertNotNil(parsed)
        XCTAssertEqual(parsed?.raw, token)

        let hash = try TokenGenerator.hashRefreshToken(padded)
        XCTAssertTrue(try TokenGenerator.verifyRefreshToken(token, matches: hash))
        XCTAssertTrue(try TokenGenerator.verifyRefreshToken(padded, matches: hash))
    }

    func testOversizedInputCannotBeUsedToProbeVerifyPath() throws {
        let token = TokenGenerator.issueRefreshToken()
        let hash = try TokenGenerator.hashRefreshToken(token)

        for multiplier in [1, 2, 4, 8] {
            let size = hardLimit + multiplier * 1000
            let candidate = String(repeating: "a", count: size)
            XCTAssertFalse(try TokenGenerator.verifyRefreshToken(candidate, matches: hash))
        }
    }

    func testOversizedInputsWithValidPrefixShapeStillRejectedByHardLimit() {
        let prefix = "rt_v1."
        let oversizedBody = String(repeating: "a", count: hardLimit)
        let candidate = prefix + oversizedBody
        XCTAssertGreaterThan(candidate.utf8.count, hardLimit)

        XCTAssertNil(TokenGenerator.parseRefreshToken(candidate))
        XCTAssertNil(TokenGenerator.lookupHash(forRefreshToken: candidate))
    }

    func testHardLimitBehaviorWithUnicodeScalarInput() {
        let unicode = String(repeating: "😀", count: hardLimit + 1)
        XCTAssertTrue(unicode.utf8.count > hardLimit)

        XCTAssertNil(TokenGenerator.parseRefreshToken(unicode))
        XCTAssertNil(TokenGenerator.lookupHash(forRefreshToken: unicode))
    }

    func testHashErrorMessageRemainsStableForHardLimitRejections() {
        let values = [
            String(repeating: "a", count: hardLimit + 1),
            String(repeating: " ", count: hardLimit + 50),
            "rt_v1." + String(repeating: "a", count: hardLimit)
        ]

        for value in values {
            XCTAssertThrowsError(try TokenGenerator.hashRefreshToken(value)) { error in
                guard let abort = error as? Abort else {
                    return XCTFail("Expected Abort for oversized value")
                }
                XCTAssertEqual(abort.status, .badRequest)
                XCTAssertEqual(abort.reason, "Refresh token format is invalid")
            }
        }
    }

    func testNoHardLimitRegressionForPreviouslyValidCasingAndWhitespace() {
        let token = TokenGenerator.issueRefreshToken()
        let variants = [
            token,
            " \(token)",
            "\n\(token)",
            "\t\(token)",
            "\(token) ",
            "\(token)\n",
            "\n\t\(token)\r\n"
        ]

        for variant in variants {
            XCTAssertNotNil(TokenGenerator.parseRefreshToken(variant))
            XCTAssertNotNil(TokenGenerator.lookupHash(forRefreshToken: variant))
        }
    }
}
