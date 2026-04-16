import Fluent // Needed because `Model`, `@ID`, `@Field`, `@OptionalField`, and timestamps live in Fluent.
import Vapor // Needed because Vapor types commonly coexist with Fluent models and future DTO conversion helpers may depend on it.

// MARK: - User (Database Model)
//
// This is a Fluent database model ONLY.
// We intentionally do NOT conform to Content to avoid exposing DB models directly over the network.
// We also avoid accidental leaking of passwordHash in API responses.
final class User: Model { // final avoids subclassing and Model is required for Fluent ORM mapping.

    // MARK: - Schema

    static let schema = "users" // Must exactly match the authoritative users table name in Postgres.

    // MARK: - Columns

    @ID(key: .id) // Fluent-managed primary key mapped to the UUID id column.
    var id: UUID? // Optional until the model is inserted and the database assigns/persists the row identity.

    @Field(key: "username") // Required unique username used as the primary public login identifier.
    var username: String // Stored normalized username string.

    @OptionalField(key: "email") // Optional because some accounts may use phone instead.
    var email: String? // Email identifier when present.

    @OptionalField(key: "phone") // Optional because some accounts may use email instead.
    var phone: String? // Phone identifier when present.

    @OptionalField(key: "email_encrypted")
    var emailEncrypted: String?

    @OptionalField(key: "phone_encrypted")
    var phoneEncrypted: String?

    @Field(key: "password_hash") // Required bcrypt hash column; plaintext must never be stored.
    var passwordHash: String // Stored password hash used during login verification.

    @Field(key: "phone_verified") // Required boolean tracking whether phone verification completed.
    var phoneVerified: Bool // False until phone OTP verification succeeds.

    @Field(key: "email_verified") // Required boolean tracking whether email verification completed.
    var emailVerified: Bool // False until email OTP verification succeeds.

    @OptionalField(key: "birthday") // Optional in the model because older rows may exist before migration/backfill.
    var birthday: Date? // Stores the committed birthday collected during signup.

    @OptionalField(key: "display_name") // Optional because older rows may predate this field or some transitional data may be incomplete.
    var displayName: String? // Stores the public-facing display name.

    @OptionalField(key: "account_type") // Optional because older rows may predate this migration.
    var accountType: String? // Stores the single committed role/account type selected during signup.

    @OptionalField(key: "fashion_interests_json") // Optional because older rows may predate this migration.
    var fashionInterestsJSON: String? // Stores serialized selected fashion-interest tags committed at signup completion.

    @Field(key: "location_permission_granted") // Required bool column with a default false value in the migration.
    var locationPermissionGranted: Bool // True only when the user explicitly opted into location usage.

    @OptionalField(key: "location_country_code") // Optional because location is not required for account creation.
    var locationCountryCode: String? // Stores country code when location was allowed/provided.

    @OptionalField(key: "location_region_code") // Optional because location is not required for account creation.
    var locationRegionCode: String? // Stores region/state/province code when location was allowed/provided.

    @OptionalField(key: "location_city") // Optional because location is not required for account creation.
    var locationCity: String? // Stores city when location was allowed/provided.

    @OptionalField(key: "location_country_code_encrypted")
    var locationCountryCodeEncrypted: String?

    @OptionalField(key: "location_region_code_encrypted")
    var locationRegionCodeEncrypted: String?

    @OptionalField(key: "location_city_encrypted")
    var locationCityEncrypted: String?

    @OptionalField(key: "guidelines_version_accepted") // Optional because older rows may predate this migration.
    var guidelinesVersionAccepted: String? // Stores the accepted terms/guidelines version.

    @OptionalField(key: "guidelines_accepted_at") // Optional because older rows may predate this migration.
    var guidelinesAcceptedAt: Date? // Stores the exact acceptance timestamp for policy auditing.

    @OptionalField(key: "profile_photo_key") // Optional because profile photo is skippable.
    var profilePhotoKey: String? // Stores the media/storage key for the user's chosen profile image.

    @OptionalField(key: "bio") // Optional because user may not have provided a bio.
    var bio: String? // Stores the user's profile bio/description shown in the profile header.

    @Field(key: "has_accepted_tc_pp") // Required boolean because legal terms/privacy acknowledgement must be persisted on the committed user record.
    var hasAcceptedTermsConditionsPrivacyPolicy: Bool // True only after signup guidelines acceptance finalizes the draft.

    @Timestamp(key: "created_at", on: .create) // Fluent automatically sets this when the row is first created.
    var createdAt: Date? // Optional until creation occurs.

    // MARK: - Init

    init() { // Fluent requires an empty initializer for decoding database rows into model instances.
    } // Intentionally empty because Fluent populates fields after initialization.

    init(
        id: UUID? = nil, // Allows tests/seeding to provide a stable ID while normal inserts can leave it nil.
        username: String, // Required because login and uniqueness depend on it.
        email: String? = nil, // Optional because not every user signs up with email.
        phone: String? = nil, // Optional because not every user signs up with phone.
        emailEncrypted: String? = nil,
        phoneEncrypted: String? = nil,
        passwordHash: String, // Required because the database requires it and login depends on it.
        phoneVerified: Bool = false, // Safe default aligned with DB default for unverified new accounts.
        emailVerified: Bool = false, // Safe default aligned with DB default for unverified new accounts.
        birthday: Date? = nil, // Optional because account creation code may fill it during signup promotion only.
        displayName: String? = nil, // Optional because older or transitional users may not have it yet.
        accountType: String? = nil, // Optional because role/account type is committed during signup completion.
        fashionInterestsJSON: String? = nil, // Optional because interests are committed later in signup completion.
        locationPermissionGranted: Bool = false, // Safe default because location is opt-in only.
        locationCountryCode: String? = nil, // Optional because location may be skipped.
        locationRegionCode: String? = nil, // Optional because location may be skipped.
        locationCity: String? = nil, // Optional because location may be skipped.
        locationCountryCodeEncrypted: String? = nil,
        locationRegionCodeEncrypted: String? = nil,
        locationCityEncrypted: String? = nil,
        guidelinesVersionAccepted: String? = nil, // Optional because terms acceptance happens later in signup.
        guidelinesAcceptedAt: Date? = nil, // Optional because terms acceptance happens later in signup.
        profilePhotoKey: String? = nil, // Optional because profile photo is skippable.
        bio: String? = nil, // Optional because user may not have provided a bio.
        hasAcceptedTermsConditionsPrivacyPolicy: Bool = false // Defaults false unless signup has explicitly captured legal acceptance.
    ) {
        self.id = id // Store provided ID or nil depending on whether this is an existing vs new user model.
        self.username = username // Store normalized username for login and uniqueness.
        self.email = email // Store email if available.
        self.phone = phone // Store phone if available.
        self.emailEncrypted = emailEncrypted
        self.phoneEncrypted = phoneEncrypted
        self.passwordHash = passwordHash // Store bcrypt hash only.
        self.phoneVerified = phoneVerified // Store committed phone verification state.
        self.emailVerified = emailVerified // Store committed email verification state.
        self.birthday = birthday // Store committed birthday from signup.
        self.displayName = displayName // Store committed display name from signup.
        self.accountType = accountType // Store committed single role/account classification.
        self.fashionInterestsJSON = fashionInterestsJSON // Store committed serialized fashion-interest tags.
        self.locationPermissionGranted = locationPermissionGranted // Store whether user opted into location usage.
        self.locationCountryCode = locationCountryCode // Store optional country code.
        self.locationRegionCode = locationRegionCode // Store optional region/state code.
        self.locationCity = locationCity // Store optional city.
        self.locationCountryCodeEncrypted = locationCountryCodeEncrypted
        self.locationRegionCodeEncrypted = locationRegionCodeEncrypted
        self.locationCityEncrypted = locationCityEncrypted
        self.guidelinesVersionAccepted = guidelinesVersionAccepted // Store accepted guidelines version.
        self.guidelinesAcceptedAt = guidelinesAcceptedAt // Store guidelines acceptance timestamp.
        self.profilePhotoKey = profilePhotoKey // Store optional profile photo media key.
        self.bio = bio // Store optional profile bio.
        self.hasAcceptedTermsConditionsPrivacyPolicy = hasAcceptedTermsConditionsPrivacyPolicy // Store committed legal acknowledgement state copied from finalized signup draft.
    }
}

// MARK: - Concurrency Compatibility

extension User: @unchecked Sendable { // Fluent models are mutable reference types, so unchecked Sendable is the practical standard approach here.
}
