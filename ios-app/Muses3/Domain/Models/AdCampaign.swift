//
//  AdCampaign.swift
//  Muses3
//
//  Created by Kojo  on 3/8/26.
//

import Foundation

struct AdCampaign: Identifiable, Hashable, Sendable, Codable {
    let id: UUID
    let title: String
    let advertiserID: UserID
    let targetURL: URL
    let imageURL: URL?
    let impressionCount: Int
    let clickCount: Int
    let status: AdCampaignStatus
    let startsAt: Date
    let endsAt: Date?
}

enum AdCampaignStatus: String, Hashable, Sendable, Codable {
    case pending, active, paused, completed, cancelled
}
