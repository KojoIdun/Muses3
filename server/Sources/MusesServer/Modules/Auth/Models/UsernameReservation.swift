import Fluent // Needed because this file defines a Fluent model used for temporary username ownership during signup.
import Vapor // Needed for general model compatibility and future server-side usage.

/// Temporary reservation record that prevents two in-progress signup drafts from taking the same username simultaneously.
///
/// Important:
/// - this is NOT the final user record
/// - this is NOT permanent ownership
/// - this is a short-lived lock used between username check and final account promotion
final class UsernameReservation: Model { // final prevents subclassing surprises and Model makes this a Fluent persistence type.

    static let schema = "username_reservations" // Exact backing table name for Fluent.

    @ID(key: .id) // Primary key for the reservation row.
    var id: UUID? // Optional until Fluent inserts the row.

    @Parent(key: "signup_draft_id") // Reservation belongs to a specific signup draft.
    var signupDraft: SignupDraft // Required because the reservation must be attributable to a single in-progress draft.

    @Field(key: "username") // Preserves the user-facing accepted username casing/form at reservation time.
    var username: String // Required so the server can echo back the accepted visible username.

    @Field(key: "username_normalized") // Canonical value used for uniqueness and collision checks.
    var usernameNormalized: String // Required because uniqueness enforcement must happen on a stable normalized representation.

    @Field(key: "expires_at") // Reservation expiration timestamp used to free abandoned names.
    var expiresAt: Date // Required because reservations are temporary.

    @Timestamp(key: "created_at", on: .create) // Fluent-managed creation timestamp.
    var createdAt: Date? // Optional until insert occurs.

    @Timestamp(key: "updated_at", on: .update) // Fluent-managed update timestamp.
    var updatedAt: Date? // Optional until the record changes.

    init() { // Fluent requires an empty initializer.
    }

    init(
        id: UUID? = nil, // Optional so tests can inject a stable identifier if needed.
        signupDraftID: UUID, // Required because every reservation belongs to a specific draft.
        username: String, // Required visible username accepted by validation.
        usernameNormalized: String, // Required canonical username used for uniqueness checks.
        expiresAt: Date // Required reservation expiration timestamp.
    ) {
        self.id = id // Store the optional primary key.
        self.$signupDraft.id = signupDraftID // Bind the reservation to its parent signup draft.
        self.username = username // Store the accepted display-facing username.
        self.usernameNormalized = usernameNormalized // Store the canonical uniqueness value.
        self.expiresAt = expiresAt // Store the reservation expiry boundary.
    }
}

extension UsernameReservation: @unchecked Sendable { // Fluent models are mutable reference types, so unchecked Sendable is the practical pattern here.
}