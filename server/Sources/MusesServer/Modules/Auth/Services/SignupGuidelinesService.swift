import Foundation // Needed for Date and JSON decoding utilities used by draft promotion logic.
import Fluent // Needed for transactional database writes and model persistence.
import Vapor // Needed for Request and Abort error semantics.

/// Service handling guidelines acceptance + draft finalization into a real user.
struct SignupGuidelinesService {

    static func acceptGuidelines(
        request: SignupGuidelinesAcceptRequestDTO,
        req: Request
    ) async throws -> SignupGuidelinesAcceptResponseDTO {

        // Capture finalization result from the transaction, then issue the auth
        // session outside it so token persistence stays in its own non-nested write.
        let finalized = try await req.db.transaction { database -> (draftId: UUID, userId: UUID, hasAcceptedTCPP: Bool, guidelinesVersionAccepted: String, acceptedAt: Date) in
            let now = Date()

            guard let draft = try await SignupDraft.find(request.draftId, on: database) else {
                throw Abort(.notFound, reason: "Signup draft not found.")
            }

            guard draft.status != .expired else {
                throw Abort(.gone, reason: "Signup draft has expired.")
            }

            guard draft.status != .completed else {
                throw Abort(.conflict, reason: "Signup draft is already completed.")
            }

            guard request.hasAcceptedTCPP else {
                throw Abort(.badRequest, reason: "You must accept the terms and privacy policy before continuing.")
            }

            guard let current = SignupStep.from(draft.currentStep), current.hasReached(.guidelines) else {
                throw Abort(.conflict, reason: "Draft is not ready for guidelines acceptance.")
            }

            guard let username = draft.username, username.isEmpty == false else {
                throw Abort(.conflict, reason: "Signup draft is missing a username.")
            }

            guard let passwordHash = draft.passwordHash, passwordHash.isEmpty == false else {
                throw Abort(.conflict, reason: "Signup draft is missing a password.")
            }

            // Keep version sanitization strict and deterministic so we can audit legal versions safely.
            let guidelinesVersion = sanitizeGuidelinesVersion(request.guidelinesVersion)
            guard guidelinesVersion.isEmpty == false else {
                throw Abort(.badRequest, reason: "Guidelines version is required.")
            }

            // Ensure uniqueness at promotion time in case another user was created after draft reservation.
            let existingByUsername = try await User.query(on: database)
                .filter(\.$username == username)
                .first()

            guard existingByUsername == nil else {
                throw Abort(.conflict, reason: "That username is no longer available.")
            }

            if let email = draft.email {
                let existingByEmail = try await User.query(on: database)
                    .filter(\.$email == email)
                    .first()

                guard existingByEmail == nil else {
                    throw Abort(.conflict, reason: "An account already exists for that email.")
                }
            }

            if let phone = draft.phone {
                let existingByPhone = try await User.query(on: database)
                    .filter(\.$phone == phone)
                    .first()

                guard existingByPhone == nil else {
                    throw Abort(.conflict, reason: "An account already exists for that phone.")
                }
            }

            let encryptedEmail = try draft.email.map { try FieldEncryptionService.encrypt($0, app: req.application) }
            let encryptedPhone = try draft.phone.map { try FieldEncryptionService.encrypt($0, app: req.application) }
            let encryptedCountryCode = try draft.locationCountryCode.map { try FieldEncryptionService.encrypt($0, app: req.application) }
            let encryptedRegionCode = try draft.locationRegionCode.map { try FieldEncryptionService.encrypt($0, app: req.application) }
            let encryptedCity = try draft.locationCity.map { try FieldEncryptionService.encrypt($0, app: req.application) }

            // Build committed user from draft values.
            let committedUser = User(
                username: username,
                email: draft.email,
                phone: draft.phone,
                emailEncrypted: encryptedEmail,
                phoneEncrypted: encryptedPhone,
                passwordHash: passwordHash,
                phoneVerified: draft.phoneVerified,
                emailVerified: draft.emailVerified,
                birthday: draft.birthday,
                displayName: draft.displayName,
                accountType: extractRole(from: draft.selectedRoleJSON),
                fashionInterestsJSON: draft.fashionInterestsJSON,
                locationPermissionGranted: draft.locationPermissionGranted,
                locationCountryCode: draft.locationCountryCode,
                locationRegionCode: draft.locationRegionCode,
                locationCity: draft.locationCity,
                locationCountryCodeEncrypted: encryptedCountryCode,
                locationRegionCodeEncrypted: encryptedRegionCode,
                locationCityEncrypted: encryptedCity,
                guidelinesVersionAccepted: guidelinesVersion,
                guidelinesAcceptedAt: now,
                profilePhotoKey: draft.profilePhotoUploadKey,
                hasAcceptedTermsConditionsPrivacyPolicy: true
            )

            try await committedUser.save(on: database)
            try await UserRoleAssignmentService.assignInitialRole(for: committedUser, on: database)

            guard let userID = committedUser.id else {
                throw Abort(.internalServerError, reason: "Failed to finalize signup user.")
            }

            let previousDraftStatus = draft.status.rawValue

            // Update draft finalization state.
            draft.guidelinesVersionAccepted = guidelinesVersion
            draft.guidelinesAcceptedAt = now
            draft.hasAcceptedTermsConditionsPrivacyPolicy = true
            draft.status = .completed
            draft.currentStep = "completed"
            draft.lastInteractedAt = now
            try await draft.save(on: database)

            // Keep audit metadata compact here because some deployed environments still
            // store `audit_log.metadata_json` in a bounded string column. Large payloads
            // (especially expanded `before_*` / `after_*` fields) can exceed that limit.
            //
            // Audit should remain best-effort at this point: once the user row and draft
            // completion state are persisted, a telemetry write failure must not roll back
            // signup finalization and surface as a 500 to the client.
            do {
                try await req.application.auditService.record(
                    AuditDescriptor(
                        action: "auth.account.create",
                        targetType: "user",
                        targetID: userID.uuidString,
                        result: "success",
                        actorUserID: userID,
                        actorType: "user",
                        metadata: [
                            "guidelines_version": guidelinesVersion,
                            "draft_id": request.draftId.uuidString,
                            "previous_draft_status": previousDraftStatus
                        ]
                    ),
                    on: req
                )
            } catch {
                req.logger.warning(
                    "signup_guidelines_accept.audit_record_failed",
                    metadata: [
                        "draft_id": .string(request.draftId.uuidString),
                        "user_id": .string(userID.uuidString),
                        "error": .string(String(describing: error))
                    ]
                )
            }

            return (
                draftId: request.draftId,
                userId: userID,
                hasAcceptedTCPP: true,
                guidelinesVersionAccepted: guidelinesVersion,
                acceptedAt: now
            )
        }

        // Issue an auth session so the client can enter the app without a separate login.
        let issued = try await SessionSecurityService.issueAuthSessionBundle(userID: finalized.userId, req: req)

        return SignupGuidelinesAcceptResponseDTO(
            draftId: finalized.draftId,
            userId: finalized.userId,
            hasAcceptedTCPP: finalized.hasAcceptedTCPP,
            guidelinesVersionAccepted: finalized.guidelinesVersionAccepted,
            acceptedAt: finalized.acceptedAt,
            nextStep: "completed",
            accessToken: issued.accessToken,
            accessTokenExpiresAt: issued.accessTokenExpiresAt,
            refreshToken: issued.refreshToken,
            refreshTokenExpiresAt: issued.refreshTokenExpiresAt
        )
    }

    private static func sanitizeGuidelinesVersion(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return "" }

        let filtered = trimmed.unicodeScalars.filter { scalar in
            CharacterSet.controlCharacters.contains(scalar) == false
        }

        return String(String.UnicodeScalarView(filtered)).prefix(40).description
    }

    private static func extractRole(from selectedRoleJSON: String?) -> String? {
        guard let selectedRoleJSON, selectedRoleJSON.isEmpty == false else { return nil }

        let data = Data(selectedRoleJSON.utf8)

        if let decodedArray = try? JSONDecoder().decode([String].self, from: data),
           let first = decodedArray.first,
           first.isEmpty == false {
            return first
        }

        if let decodedString = try? JSONDecoder().decode(String.self, from: data),
           decodedString.isEmpty == false {
            return decodedString
        }

        return selectedRoleJSON
    }
}
