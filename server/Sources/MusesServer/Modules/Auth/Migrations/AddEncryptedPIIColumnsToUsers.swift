import Fluent

struct AddEncryptedPIIColumnsToUsers: AsyncMigration {
    func prepare(on database: any Database) async throws {
        try await database.schema(User.schema)
            .field("email_encrypted", .string)
            .field("phone_encrypted", .string)
            .field("location_country_code_encrypted", .string)
            .field("location_region_code_encrypted", .string)
            .field("location_city_encrypted", .string)
            .update()
    }

    func revert(on database: any Database) async throws {
        try await database.schema(User.schema)
            .deleteField("location_city_encrypted")
            .deleteField("location_region_code_encrypted")
            .deleteField("location_country_code_encrypted")
            .deleteField("phone_encrypted")
            .deleteField("email_encrypted")
            .update()
    }
}
