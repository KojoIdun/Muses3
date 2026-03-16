import Fluent // Needed because this file defines a Fluent database model with property wrappers like @ID, @Field, and @OptionalField.
import Vapor // Needed because Vapor types are commonly used alongside Fluent and may be useful for future DTO conversions.

// MARK: - SignupDraftStatus
//
// Centralized raw-value status type for signup draft lifecycle state.
// We store the raw string in the database for simplicity and easy querying.
enum SignupDraftStatus: String, Codable { // Codable is required so Fluent can store and load this enum cleanly.
    case inProgress = "in_progress" // Draft exists and the user is actively progressing through signup.
    case awaitingIdentifierVerification = "awaiting_identifier_verification" // Draft has an email/phone collected and is waiting for code verification.
    case identifierVerified = "identifier_verified" // The chosen email/phone has been verified successfully.
    case completed = "completed" // Draft has already been promoted into a real user and must not be reused.
    case expired = "expired" // Draft lifetime elapsed and it should be cleaned up.
    case cancelled = "cancelled" // User or server explicitly cancelled this draft.
}

// MARK: - SignupMethod
//
// Tracks which identifier path the user chose for signup.
enum SignupMethod: String, Codable { // Codable is required so Fluent can persist the enum.
    case email = "email" // Signup is progressing through an email verification path.
    case phone = "phone" // Signup is progressing through a phone verification path.
}

// MARK: - SignupDraft
//
// This is the persistence model for incomplete signup progress.
// IMPORTANT:
// - This is NOT a real user.
// - This is the temporary container for multi-step signup.
// - Abandoned drafts can be expired and deleted safely without polluting the users table.
final class SignupDraft: Model { // final avoids subclassing and Model is required for Fluent persistence.

    // MARK: Schema

    static let schema = "signup_drafts" // This model maps to the signup_drafts table.

    // MARK: Columns

    @ID(key: .id) // Primary key for the signup draft row.
    var id: UUID? // Optional until the row is inserted by Fluent.

    @Field(key: "draft_token") // Opaque token used to resume/update the draft safely from the client.
    var draftToken: String // Required because every draft must have a resumable public token.

    @Enum(key: "status") // Status enum stored in the database for draft lifecycle queries.
    var status: SignupDraftStatus // Required because the server must know whether the draft is active, completed, expired, etc.

    @OptionalEnum(key: "signup_method") // Email or phone path; optional at very beginning until the user chooses.
    var signupMethod: SignupMethod? // Nil means the user has not chosen email vs phone yet.

    @OptionalField(key: "email") // Optional because some users may choose phone instead.
    var email: String? // Holds the email identifier when the signup method is email.

    @OptionalField(key: "phone") // Optional because some users may choose email instead.
    var phone: String? // Holds the phone identifier when the signup method is phone.

    @Field(key: "email_verified") // Required boolean so the draft can track verified email status independently from a real user.
    var emailVerified: Bool // False until email verification succeeds.

    @Field(key: "phone_verified") // Required boolean so the draft can track verified phone status independently from a real user.
    var phoneVerified: Bool // False until phone verification succeeds.

    @OptionalField(key: "birthday") // Optional at row creation because birthday may be collected in an early but separate signup step.
    var birthday: Date? // Holds the user's birthday once submitted.

    @OptionalField(key: "username") // Optional until the username step is completed.
    var username: String? // Original username as entered by the user.

    @OptionalField(key: "username_normalized") // Optional until username exists; used for uniqueness checks and reservation logic.
    var usernameNormalized: String? // Lowercased/sanitized username used for fast availability checks.

    @OptionalField(key: "password_hash") // Optional because password may be collected later in the signup flow.
    var passwordHash: String? // Stores only a hash, never plaintext password.

    @OptionalField(key: "display_name") // Optional until the display name step is completed.
    var displayName: String? // Public-facing display name collected during signup.

    @Field(key: "location_permission_granted") // Required because location is optional and permission-aware.
    var locationPermissionGranted: Bool // False by default; true only when user explicitly allows location usage.

    @OptionalField(key: "location_country_code") // Optional because location may be skipped.
    var locationCountryCode: String? // Stores the country code when location is provided.

    @OptionalField(key: "location_region_code") // Optional because location may be skipped or partially available.
    var locationRegionCode: String? // Stores a state/region/province code if available.

    @OptionalField(key: "location_city") // Optional because location may be skipped or only partially resolved.
    var locationCity: String? // Stores a user-level city string if available and permitted.

    @OptionalField(key: "selected_role_json") // Optional because role selection happens later in signup.
    var selectedRoleJSON: String? // Stores serialized selected roles for the draft until user creation.

    @OptionalField(key: "fashion_interests_json") // Optional because interests are selected in a later signup step.
    var fashionInterestsJSON: String? // Stores serialized selected fashion-interest tags for the draft until user creation.

    @OptionalField(key: "guidelines_version_accepted") // Optional because terms/guidelines are accepted late in the flow.
    var guidelinesVersionAccepted: String? // Stores the accepted guidelines version for audit/promote logic.

    @OptionalField(key: "guidelines_accepted_at") // Optional because guidelines may not yet have been accepted.
    var guidelinesAcceptedAt: Date? // Timestamp of acceptance used during promotion to a real user.

    @Field(key: "has_accepted_tc_pp") // Required boolean because legal acknowledgement must be explicitly tracked server-side.
    var hasAcceptedTermsConditionsPrivacyPolicy: Bool // True only after the user explicitly checks acceptance for terms+privacy in the guidelines step.

    @OptionalField(key: "profile_photo_upload_key") // Optional because profile photo is later and skippable.
    var profilePhotoUploadKey: String? // Temporary storage key if photo upload begins before final completion.

    @Field(key: "current_step") // Required because the client/server need to know where the user is in the multi-screen flow.
    var currentStep: String // Tracks the current step name for resume behavior and server-side flow understanding.

    @Field(key: "last_interacted_at") // Required because expiration should be based on activity as well as creation time.
    var lastInteractedAt: Date // Updated whenever the draft changes meaningfully.

    @Field(key: "expires_at") // Required because dropped signups must be deleted.
    var expiresAt: Date // Draft becomes invalid and eligible for cleanup after this time.

    @Timestamp(key: "created_at", on: .create) // Automatically set when the row is first inserted.
    var createdAt: Date? // Optional until creation occurs.

    @Timestamp(key: "updated_at", on: .update) // Automatically updated when the row changes.
    var updatedAt: Date? // Optional until at least one update occurs.

    // MARK: Init

    init() { // Fluent requires an empty initializer for database decoding.
    } // Intentionally empty because Fluent populates fields after initialization.

    init(
        id: UUID? = nil, // Optional so tests or seeds can inject an ID, while normal creation can leave it nil.
        draftToken: String, // Required because drafts need a resumable public token immediately.
        status: SignupDraftStatus = .inProgress, // Defaults to in-progress because a new draft starts incomplete.
        signupMethod: SignupMethod? = nil, // Optional because method choice may happen after birthday.
        email: String? = nil, // Optional because some drafts use phone instead.
        phone: String? = nil, // Optional because some drafts use email instead.
        emailVerified: Bool = false, // Safe default because a new draft begins unverified.
        phoneVerified: Bool = false, // Safe default because a new draft begins unverified.
        birthday: Date? = nil, // Optional because draft creation may happen before or after birthday submission depending on endpoint design.
        username: String? = nil, // Optional because username is collected later.
        usernameNormalized: String? = nil, // Optional because username may not exist yet.
        passwordHash: String? = nil, // Optional because password is collected later.
        displayName: String? = nil, // Optional because display name is collected later.
        locationPermissionGranted: Bool = false, // Safe default because location must be opt-in.
        locationCountryCode: String? = nil, // Optional because location can be skipped.
        locationRegionCode: String? = nil, // Optional because location can be skipped.
        locationCity: String? = nil, // Optional because location can be skipped.
        selectedRoleJSON: String? = nil, // Optional because role selection happens later.
        fashionInterestsJSON: String? = nil, // Optional because interests are selected later.
        guidelinesVersionAccepted: String? = nil, // Optional because terms are accepted later.
        guidelinesAcceptedAt: Date? = nil, // Optional because terms may not yet have been accepted.
        hasAcceptedTermsConditionsPrivacyPolicy: Bool = false, // Defaults to false because legal acknowledgement must be an explicit opt-in action.
        profilePhotoUploadKey: String? = nil, // Optional because photo is skippable and later in flow.
        currentStep: String, // Required because resume behavior depends on knowing the current step.
        lastInteractedAt: Date, // Required because inactivity cleanup depends on this timestamp.
        expiresAt: Date // Required because draft cleanup depends on a hard expiration.
    ) {
        self.id = id // Store the optional ID value for new vs existing model instances.
        self.draftToken = draftToken // Store the resumable public token for this signup draft.
        self.status = status // Store the lifecycle status for flow control and cleanup.
        self.signupMethod = signupMethod // Store the optional signup method when chosen.
        self.email = email // Store email if the user chose the email path.
        self.phone = phone // Store phone if the user chose the phone path.
        self.emailVerified = emailVerified // Store draft-level email verification state.
        self.phoneVerified = phoneVerified // Store draft-level phone verification state.
        self.birthday = birthday // Store birthday once collected.
        self.username = username // Store the user-facing username text.
        self.usernameNormalized = usernameNormalized // Store normalized username for uniqueness checks.
        self.passwordHash = passwordHash // Store only the hashed password, never plaintext.
        self.displayName = displayName // Store display name once collected.
        self.locationPermissionGranted = locationPermissionGranted // Store whether the user explicitly allowed location usage.
        self.locationCountryCode = locationCountryCode // Store country code if available and permitted.
        self.locationRegionCode = locationRegionCode // Store region code if available and permitted.
        self.locationCity = locationCity // Store city if available and permitted.
        self.selectedRoleJSON = selectedRoleJSON // Store serialized roles until promotion to real user.
        self.fashionInterestsJSON = fashionInterestsJSON // Store serialized fashion-interest tags until promotion to real user.
        self.guidelinesVersionAccepted = guidelinesVersionAccepted // Store accepted guidelines version if already accepted.
        self.guidelinesAcceptedAt = guidelinesAcceptedAt // Store guidelines acceptance timestamp if already accepted.
        self.hasAcceptedTermsConditionsPrivacyPolicy = hasAcceptedTermsConditionsPrivacyPolicy // Store whether the legal terms/privacy acknowledgement checkbox has been accepted.
        self.profilePhotoUploadKey = profilePhotoUploadKey // Store temporary photo upload key if present.
        self.currentStep = currentStep // Store the current step for resume and flow recovery.
        self.lastInteractedAt = lastInteractedAt // Store activity timestamp for inactivity-aware expiration.
        self.expiresAt = expiresAt // Store hard expiration for cleanup.
    }
}

// MARK: - Concurrency Compatibility

extension SignupDraft: @unchecked Sendable { // Fluent models are mutable reference types, so unchecked Sendable is the standard practical approach here.
}
