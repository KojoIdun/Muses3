//
//  VaporAPIClient+SignupStart.swift
//  Muses3
//
//  Created by Kojo  on 3/10/26.
//  Signup-start APIClient behavior for the concrete Vapor transport client.
//
//  This file exists so:
//  - VaporAPIClient.swift can stop growing as one giant endpoint file,
//  - signup-start behavior stays grouped by endpoint family,
//  - public API surface remains unchanged for all current callers.
//
//  Important:
//  - this file does not introduce a new client type,
//  - this file extends the existing VaporAPIClient type,
//  - existing referencers should keep calling the same method names.
//

import Foundation // Needed for JSON encoding/decoding helpers and async networking support.

extension VaporAPIClient { // Extend the existing concrete client so public call sites do not need to change.

    // MARK: - Signup Start

    func startSignup(
        _ request: SignupStartRequestDTO // Raw signup-start request DTO received from higher layers.
    ) async throws -> SignupStartResponseDTO { // Starts a signup draft on the backend and returns typed next-step metadata.

        let sanitizedMethod = request.method // Normalize method at the client boundary so unsupported transport values are rejected early.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace from picker-derived values.
            .lowercased() // Normalize case so comparisons remain deterministic.

        guard sanitizedMethod == "email" || sanitizedMethod == "phone" else { // Reject unsupported signup methods before any network activity.
            throw APIClientError.invalidInput(reason: "Signup method must be email or phone.") // Typed invalid-input error keeps caller behavior deterministic.
        }

        let sanitizedEmail = request.email.map { sanitizeEmail($0) } // Normalize email when present so backend uniqueness checks receive canonical input.
        let sanitizedPhone = request.phone.map { sanitizePhone($0) } // Normalize phone when present so backend receives digits-only transport input.

        if sanitizedMethod == "email" { // Email path must carry a valid non-empty email and no phone payload.
            guard let email = sanitizedEmail, email.isEmpty == false else { // Reject missing email before network activity.
                throw APIClientError.invalidInput(reason: "Email is required for email signup.") // Typed invalid-input error keeps caller behavior deterministic.
            }
            guard sanitizedPhone == nil || sanitizedPhone == "" else { // Reject conflicting phone payloads on the email path.
                throw APIClientError.invalidInput(reason: "Phone must not be included for email signup.") // Typed invalid-input error keeps payload shape deterministic.
            }
            _ = email // Keep the validated email binding explicit for readability and future local checks.
        }

        if sanitizedMethod == "phone" { // Phone path must carry a valid non-empty phone and no email payload.
            guard let phone = sanitizedPhone, phone.isEmpty == false else { // Reject missing phone before network activity.
                throw APIClientError.invalidInput(reason: "Phone number is required for phone signup.") // Typed invalid-input error keeps caller behavior deterministic.
            }
            guard sanitizedEmail == nil || sanitizedEmail == "" else { // Reject conflicting email payloads on the phone path.
                throw APIClientError.invalidInput(reason: "Email must not be included for phone signup.") // Typed invalid-input error keeps payload shape deterministic.
            }
            _ = phone // Keep the validated phone binding explicit for readability and future local checks.
        }

        let requestBody = SignupStartRequestDTO(
            birthday: request.birthday, // Preserve the authoritative birthday value because server-side age policy remains the source of truth.
            method: sanitizedMethod, // Send normalized signup method so backend routing logic stays deterministic.
            email: sanitizedMethod == "email" ? sanitizedEmail : nil, // Only send email for the email path so the payload matches backend expectations.
            phone: sanitizedMethod == "phone" ? sanitizedPhone : nil // Only send phone for the phone path so the payload matches backend expectations.
        )

        return try await sendJSONRequest(
            pathComponents: ["auth", "signup", "start"], // Exact backend route for signup draft creation.
            method: "POST", // Signup start creates a new draft and therefore must be POST.
            body: requestBody, // Encode the signup-start DTO as the outbound JSON body.
            requiresAuthorization: false, // Signup start happens before authenticated session establishment.
            responseType: SignupStartResponseDTO.self, // Successful signup start returns typed draft and next-step metadata.
            decodingFailureReason: "Unexpected response format from /auth/signup/start." // Loud failure message helps catch DTO drift quickly during development.
        )
    }
}
