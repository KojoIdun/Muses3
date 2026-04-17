//
//  StoreItem.swift
//  Muses3
//
//  Created by Kojo  on 3/8/26.
//

import Foundation

struct StoreItem: Identifiable, Hashable, Sendable, Codable {
    let id: UUID
    let creatorID: UserID
    let title: String
    let description: String?
    let price: Decimal
    let currency: String
    let coverImageURL: URL?
    let isAvailable: Bool
    let purchaseCount: Int
    let createdAt: Date
    let isSoldOut: Bool
}
