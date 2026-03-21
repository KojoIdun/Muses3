import Foundation
import Vapor

struct AbuseSignal: Content {
    let id: UUID
    let fingerprint: String
    let reason: String
}
