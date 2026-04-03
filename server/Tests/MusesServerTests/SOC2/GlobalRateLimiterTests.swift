import Foundation
import XCTest
@testable import MusesServer

final class GlobalRateLimiterTests: XCTestCase {
    func testInMemoryStoreAllowsThenBlocksWithinWindow() async {
        let store = InMemoryRateLimitStore()
        let now = Date()

        let first = await store.evaluate(key: "user:1", limit: 2, windowSeconds: 60, now: now)
        let second = await store.evaluate(key: "user:1", limit: 2, windowSeconds: 60, now: now)
        let third = await store.evaluate(key: "user:1", limit: 2, windowSeconds: 60, now: now)

        XCTAssertTrue(first.allowed)
        XCTAssertTrue(second.allowed)
        XCTAssertFalse(third.allowed)
        XCTAssertEqual(third.remaining, 0)
    }

    func testInMemoryStoreResetsAfterWindow() async {
        let store = InMemoryRateLimitStore()
        let now = Date()

        _ = await store.evaluate(key: "user:1", limit: 1, windowSeconds: 1, now: now)
        let blocked = await store.evaluate(key: "user:1", limit: 1, windowSeconds: 1, now: now)
        XCTAssertFalse(blocked.allowed)

        let afterWindow = now.addingTimeInterval(2)
        let allowedAgain = await store.evaluate(key: "user:1", limit: 1, windowSeconds: 1, now: afterWindow)
        XCTAssertTrue(allowedAgain.allowed)
    }

    func testCleanupRemovesExpiredEntries() async {
        let store = InMemoryRateLimitStore()
        let now = Date()

        _ = await store.evaluate(key: "user:old", limit: 1, windowSeconds: 1, now: now)
        await store.cleanup(olderThan: now.addingTimeInterval(5), windowSeconds: 1)

        let decision = await store.evaluate(key: "user:old", limit: 1, windowSeconds: 1, now: now.addingTimeInterval(5))
        XCTAssertTrue(decision.allowed)
    }

    func testRateLimitHeadersContainRequiredValues() {
        let decision = RateLimitDecision(allowed: true, remaining: 10, resetAt: Date(timeIntervalSince1970: 1_700_000_000))
        let headers = GlobalRateLimiter.rateLimitHeaders(for: decision)
        XCTAssertEqual(headers.first(name: "X-RateLimit-Remaining"), "10")
        XCTAssertEqual(headers.first(name: "X-RateLimit-Reset"), "1700000000")
    }
}
