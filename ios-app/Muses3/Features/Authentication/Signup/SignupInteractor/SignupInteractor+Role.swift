import Foundation // Needed for UUID and role-input sanitization used by signup role-step requests.

extension SignupInteractor { // Extend existing concrete interactor so public call sites do not change.

    // MARK: - Signup Role

    func submitSignupRole(
        draftId: UUID,
        role: String
    ) async throws -> SignupRoleResponseDTO {
        telemetry.signupDraftOperationStarted(operation: "signup_role", draftID: draftId)

        let sanitizedRole = sanitizeRole(role)
        guard sanitizedRole.isEmpty == false else {
            throw APIClientError.invalidInput(reason: "Please select a role.")
        }

        let request = SignupRoleRequestDTO(
            draftId: draftId,
            role: sanitizedRole
        )

        do {
            let response = try await apiClient.submitSignupRole(request)
            telemetry.signupDraftOperationSucceeded(
                operation: "signup_role",
                draftID: draftId,
                metadata: [
                    "accepted_role": response.role,
                    "role": response.role,
                    "next_step": response.nextStep
                ]
            )
            return response
        } catch {
            telemetry.signupDraftOperationFailed(operation: "signup_role", draftID: draftId, reason: "request_failed")
            throw error
        }
    }

    // MARK: - Helpers

    private func sanitizeRole(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return "" }

        let filteredScalars = trimmed.unicodeScalars.filter { scalar in
            CharacterSet.controlCharacters.contains(scalar) == false
        }

        let cleaned = String(String.UnicodeScalarView(filteredScalars))
        let collapsed = cleaned.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        let bounded = String(collapsed.prefix(SignupInputPolicy.maximumRoleLength))
        let normalized = bounded
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(with: Locale(identifier: "en_US_POSIX"))
        let allowedRoles = Set(SignupRoleOption.allCases.map(\.backendValue))
        return allowedRoles.contains(normalized) ? normalized : ""
    }
}
