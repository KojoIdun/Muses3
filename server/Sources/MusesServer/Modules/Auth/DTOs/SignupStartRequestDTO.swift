import Foundation // Needed for Date used by birthday.
import Vapor // Needed for Content so Vapor can decode this DTO from JSON request bodies.

/// Request DTO for starting a multi-step signup draft.
///
/// This is the first server boundary for signup.
/// It creates or initializes a signup draft using:
/// - birthday
/// - chosen identifier method
/// - the initial email or phone value
///
/// The server will validate:
/// - birthday eligibility
/// - method support
/// - identifier shape/safety
struct SignupStartRequestDTO: Content, Sendable {

    /// User birthday collected at the first signup step.
    ///
    /// This is used for age-gating and eligibility checks
    /// before the rest of signup continues.
    let birthday: Date

    /// Identifier path selected by the user.
    ///
    /// Expected values for now:
    /// - "email"
    /// - "phone"
    let method: String

    /// Email value when `method == "email"`.
    ///
    /// Nil when the signup method is phone.
    let email: String?

    /// Phone value when `method == "phone"`.
    ///
    /// Nil when the signup method is email.
    let phone: String?

    var supportsDraftCredential: Bool?
}
