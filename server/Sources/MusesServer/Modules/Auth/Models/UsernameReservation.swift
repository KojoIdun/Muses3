import Fluent // Needed because this file defines a Fluent model and uses Fluent persistence property wrappers.
import Vapor // Needed for general server-side model compatibility alongside Fluent.

// MARK: - UsernameReservation
//
// This model temporarily reserves a normalized username for a signup draft.
// Purpose:
// - prevent race conditions during signup
// - support fast availability checks
// - allow abandoned reservations to expire and be deleted safely
final class UsernameReservation: Model { // final avoids subclassing surprises and Model is required for Fluent ORM mapping.

    // MARK: - Schema

    static let schema = "username_reservations" // Must exactly match the migration table name.

    // MARK: - Primary Key

    @ID(key: .id) // Primary key for the reservation row.
    var id: UUID? // Optional until inserted by Fluent.

    // MARK: - Relationships

    @Parent(key: "signup_draft_id") // Each reservation belongs to exactly one signup draft.
    var signupDraft: SignupDraft // Required because reservations only exist in the context of an in-progress draft.

    // MARK: - Fields

    @Field(key: "username_normalized") // Stores the normalized username string being reserved.
    var usernameNormalized: String // Required because uniqueness/race-prevention depends on this exact normalized value.

    @Field(key: "expires_at") // Hard expiration for this reservation.
    var expiresAt: Date // Required because abandoned reservations must be releasable automatically.

    @Timestamp(key: "created_at", on: .create) // Fluent-managed creation timestamp.
    var createdAt: Date? // Optional until creation occurs.

    @Timestamp(key: "updated_at", on: .update) // Fluent-managed update timestamp.
    var updatedAt: Date? // Optional until the row is updated.

    // MARK: - Init

    init() { // Fluent requires an empty initializer for decoding.
    } // Intentionally empty because Fluent hydrates fields after initialization.

    init(
        id: UUID? = nil, // Optional so tests or seed logic can inject a stable ID if needed.
        signupDraftID: UUID, // Required because every reservation must belong to a draft.
        usernameNormalized: String, // Required because the reservation is defined by the normalized username value.
        expiresAt: Date // Required because reservations must expire automatically.
    ) {
        self.id = id // Store optional primary key for new or seeded model instances.
        self.$signupDraft.id = signupDraftID // Bind the reservation to its parent signup draft.
        self.usernameNormalized = usernameNormalized // Store the reserved normalized username value.
        self.expiresAt = expiresAt // Store the reservation expiration time.
    }
}

// MARK: - Concurrency Compatibility

extension UsernameReservation: @unchecked Sendable { // Fluent models are mutable reference types, so unchecked Sendable is the practical standard pattern here.
}