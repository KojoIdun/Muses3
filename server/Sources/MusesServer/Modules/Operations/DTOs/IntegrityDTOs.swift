import Vapor

struct IntegrityVerificationResponseDTO: Content {
    let entity: String
    let entityID: UUID
    let valid: Bool
    let expectedHash: String
    let storedHash: String?
}
