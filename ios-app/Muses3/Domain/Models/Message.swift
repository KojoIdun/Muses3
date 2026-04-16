//
//  Message .swift
//  Muses3
//
//  Created by Kojo  on 3/1/26.
//

import Foundation

struct Message: Identifiable, Hashable, Sendable, Codable {
    let id: MessageID
    let threadID: UUID
    let senderID: UserID
    let body: String?
    let attachmentURL: URL?
    let attachmentKind: MessageAttachmentKind?
    let sentAt: Date
    let readAt: Date?
    let isFromCurrentUser: Bool
}

enum MessageAttachmentKind: String, Hashable, Sendable, Codable {
    case image, video, audio, storeItem
}
