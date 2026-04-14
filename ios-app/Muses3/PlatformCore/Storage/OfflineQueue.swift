//
//  OfflineQueue.swift
//  Muses3
//
//  Created by Kojo  on 3/8/26.
//

import Foundation

public struct OfflineQueueItem: Sendable, Codable, Equatable {
    public let id: UUID
    public let operation: String
    public let payload: Data
    public let featureArea: FeatureArea
    public let createdAt: Date
    public var attemptCount: Int
    public var nextAttemptAt: Date

    public init(
        id: UUID = UUID(),
        operation: String,
        payload: Data,
        featureArea: FeatureArea,
        createdAt: Date = Date(),
        attemptCount: Int = 0,
        nextAttemptAt: Date = Date()
    ) {
        self.id = id
        self.operation = operation
        self.payload = payload
        self.featureArea = featureArea
        self.createdAt = createdAt
        self.attemptCount = attemptCount
        self.nextAttemptAt = nextAttemptAt
    }
}

public protocol OfflineQueue: Sendable {
    func enqueue(_ item: OfflineQueueItem) async
    func dueItems(now: Date, limit: Int) async -> [OfflineQueueItem]
    func markSucceeded(id: UUID) async
    func markFailed(id: UUID, retryAt: Date) async
}

public actor InMemoryOfflineQueue: OfflineQueue {
    private var items: [OfflineQueueItem] = []

    public init() {}

    public func enqueue(_ item: OfflineQueueItem) async {
        items.append(item)
    }

    public func dueItems(now: Date = Date(), limit: Int = 20) async -> [OfflineQueueItem] {
        let ready = items
            .filter { $0.nextAttemptAt <= now }
            .sorted { $0.createdAt < $1.createdAt }
        return Array(ready.prefix(max(1, limit)))
    }

    public func markSucceeded(id: UUID) async {
        items.removeAll { $0.id == id }
    }

    public func markFailed(id: UUID, retryAt: Date) async {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].attemptCount += 1
        items[index].nextAttemptAt = retryAt
    }
}
