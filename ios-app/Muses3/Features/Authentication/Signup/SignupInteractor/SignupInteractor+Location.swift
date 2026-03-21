import Foundation // Needed for UUID and string sanitization used by signup location-step requests.

extension SignupInteractor { // Extend existing concrete interactor so public call sites do not change.

    // MARK: - Signup Location

    func submitSignupLocation(
        draftId: UUID,
        locationPermissionGranted: Bool,
        countryCode: String?,
        regionCode: String?,
        city: String?
    ) async throws -> SignupLocationResponseDTO {
        telemetry.signupDraftOperationStarted(operation: "signup_location", draftID: draftId, metadata: ["location_permission_granted": String(locationPermissionGranted)])

        let request = SignupLocationRequestDTO(
            draftId: draftId,
            locationPermissionGranted: locationPermissionGranted,
            countryCode: sanitizeLocationCode(countryCode),
            regionCode: sanitizeLocationText(regionCode),
            city: sanitizeLocationText(city)
        )

        do {
            let response = try await apiClient.submitSignupLocation(request)
            telemetry.signupDraftOperationSucceeded(
                operation: "signup_location",
                draftID: draftId,
                metadata: [
                    "next_step": response.nextStep,
                    "location_permission_granted": String(response.locationPermissionGranted),
                    "has_country_code": String(response.countryCode != nil),
                    "has_region_code": String(response.regionCode != nil),
                    "has_city": String(response.city != nil)
                ]
            )
            return response
        } catch {
            telemetry.signupDraftOperationFailed(operation: "signup_location", draftID: draftId, reason: "request_failed")
            throw error
        }
    }

    func moveSignupDraftBack(
        draftId: UUID
    ) async throws -> SignupBackResponseDTO {
        telemetry.signupDraftOperationStarted(operation: "signup_back", draftID: draftId)

        let request = SignupBackRequestDTO(draftId: draftId)
        do {
            let response = try await apiClient.moveSignupDraftBack(request)
            telemetry.signupDraftOperationSucceeded(operation: "signup_back", draftID: draftId, metadata: ["current_step": response.currentStep, "expires_at": response.expiresAt.ISO8601Format()])
            return response
        } catch {
            telemetry.signupDraftOperationFailed(operation: "signup_back", draftID: draftId, reason: "request_failed")
            throw error
        }
    }

    // MARK: - Helpers

    private func sanitizeLocationCode(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return nil }
        let lettersOnly = trimmed.unicodeScalars.filter { CharacterSet.letters.contains($0) }
        let normalized = String(String.UnicodeScalarView(lettersOnly)).uppercased(with: Locale(identifier: "en_US_POSIX"))
        guard normalized.isEmpty == false else { return nil }
        return String(normalized.prefix(SignupInputPolicy.maximumCountryCodeLength))
    }

    private func sanitizeLocationText(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return nil }

        let filteredScalars = trimmed.unicodeScalars.filter { scalar in
            CharacterSet.controlCharacters.contains(scalar) == false
        }

        let cleaned = String(String.UnicodeScalarView(filteredScalars))
        let collapsed = cleaned.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        let bounded = String(collapsed.prefix(SignupInputPolicy.maximumLocationTextLength))
        return bounded.isEmpty ? nil : bounded
    }
}
