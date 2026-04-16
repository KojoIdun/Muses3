//
//  Notification.swift
//  Muses3
//
//  Created by Kojo  on 3/8/26.
//

import Foundation

struct AppNotification: Identifiable, Hashable, Sendable, Codable {
    let id: UUID
    let kind: NotificationKind
    let actorID: UserID?
    let actorUsername: String?
    let targetID: String?
    let body: String
    let isRead: Bool
    let createdAt: Date
}

enum NotificationKind: String, Hashable, Sendable, Codable {
    case like, comment, follow, mention, groupInvite, storeOrder, message, system
}
