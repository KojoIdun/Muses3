import Fluent
import Foundation

final class Permission: Model {
    static let schema = "permissions"

    @ID(key: .id)
    var id: UUID?

    @Field(key: "key")
    var key: String

    @OptionalField(key: "description")
    var description: String?

    init() {}

    init(id: UUID? = nil, key: String, description: String? = nil) {
        self.id = id
        self.key = key
        self.description = description
    }
}

extension Permission: @unchecked Sendable {}
