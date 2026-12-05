import Fluent
import FluentSQLiteDriver
import XCTVapor
@testable import MusesServer

final class SignupDraftRecoveryTests: XCTestCase {
    func testResumeUsesDraftDeadlineAndRequiresCredential() async throws {
        let app = try await makeApp()
        do {
            let now = Date()
            let draft = SignupDraft(
                draftToken: SignupDraftAccess.storedCredential(for: "resume-token"),
                status: .identifierVerified,
                signupMethod: .email,
                emailVerified: true,
                currentStep: "guidelines",
                lastInteractedAt: now,
                expiresAt: now.addingTimeInterval(3600)
            )
            try await draft.create(on: app.db)
            let id = try draft.requireID()
            try await SignupVerificationChallenge(
                signupDraftID: id,
                type: .email,
                destinationHash: "destination",
                codeHash: "code",
                resendAfter: now.addingTimeInterval(-900),
                expiresAt: now.addingTimeInterval(-600)
            ).create(on: app.db)

            try await assertResume(app, id: id, credential: "wrong", outcome: "missing")
            try await assertResume(app, id: id, credential: "resume-token", outcome: "active", step: "guidelines")

            draft.expiresAt = now.addingTimeInterval(-1)
            try await draft.save(on: app.db)
            try await assertResume(app, id: id, credential: "resume-token", outcome: "expired")
            try await app.test(.POST, "/auth/signup/guidelines/accept", beforeRequest: { request in
                request.headers.replaceOrAdd(name: SignupDraftAccess.credentialHeader, value: "resume-token")
                try request.content.encode(SignupGuidelinesAcceptRequestDTO(
                    draftId: id, hasAcceptedTCPP: true, guidelinesVersion: "v1"
                ))
            }, afterResponse: { response async in
                XCTAssertEqual(response.status, .gone)
                XCTAssertEqual(response.headers.first(name: SignupDraftAccess.outcomeHeader), "expired")
            })

            draft.status = .completed
            try await draft.save(on: app.db)
            try await assertResume(app, id: id, credential: "resume-token", outcome: "completed")
        } catch {
            try await app.asyncShutdown()
            throw error
        }
        try await app.asyncShutdown()
    }

    func testPhoneVerificationRequiresDraftCredentialAndBackRemainsAvailable() async throws {
        let app = try await makeApp()
        do {
            let now = Date()
            let credential = "phone-draft-test-credential"
            let code = "123456"
            let draft = SignupDraft(
                draftToken: SignupDraftAccess.storedCredential(for: credential),
                status: .awaitingIdentifierVerification, signupMethod: .phone,
                phone: "+12025550100", currentStep: "verify_identifier",
                lastInteractedAt: now, expiresAt: now.addingTimeInterval(3600)
            )
            try await draft.create(on: app.db)
            let id = try draft.requireID()
            try await SignupVerificationChallenge(
                signupDraftID: id, type: .phone, destinationHash: "test-destination",
                codeHash: Bcrypt.hash(code), resendAfter: now, expiresAt: now.addingTimeInterval(600)
            ).create(on: app.db)

            let verification = SignupVerifyCodeDTO(draftId: id, code: code, type: "phone")
            try await app.test(.POST, "/auth/signup/verify", beforeRequest: {
                try $0.content.encode(verification)
            }, afterResponse: { response async in
                XCTAssertEqual(response.status, .notFound)
                XCTAssertEqual(response.headers.first(name: SignupDraftAccess.outcomeHeader), "missing")
            })
            try await app.test(.POST, "/auth/signup/verify", beforeRequest: {
                $0.headers.replaceOrAdd(name: SignupDraftAccess.credentialHeader, value: credential)
                try $0.content.encode(verification)
            }, afterResponse: { response async throws in
                XCTAssertEqual(response.status, .ok)
                XCTAssertTrue(try response.content.decode(SignupVerifyCodeResponseDTO.self).identifierVerified)
            })
            try await app.test(.POST, "/auth/signup/back", beforeRequest: {
                $0.headers.replaceOrAdd(name: SignupDraftAccess.credentialHeader, value: credential)
                try $0.content.encode(SignupBackRequestDTO(draftId: id))
            }, afterResponse: { response async throws in
                XCTAssertEqual(response.status, .ok)
                XCTAssertEqual(try response.content.decode(SignupBackResponseDTO.self).currentStep, "verify_identifier")
            })
        } catch {
            try await app.asyncShutdown()
            throw error
        }
        try await app.asyncShutdown()
    }

    func testCleanupDeletesOnlyEligibleDraftsAndCascadesChallenges() async throws {
        let app = try await makeApp()
        do {
            let now = Date()
            let active = SignupDraft(
                draftToken: "active", currentStep: "username", lastInteractedAt: now,
                expiresAt: now.addingTimeInterval(3600)
            )
            let expired = SignupDraft(
                draftToken: "expired", currentStep: "guidelines", lastInteractedAt: now,
                expiresAt: now.addingTimeInterval(-1)
            )
            let completed = SignupDraft(
                draftToken: "completed", status: .completed, currentStep: "completed",
                lastInteractedAt: now, expiresAt: now.addingTimeInterval(-1)
            )
            let oldCompletion = SignupDraft(
                draftToken: "old-completion", status: .completed, currentStep: "completed",
                lastInteractedAt: now.addingTimeInterval(-SignupDraftCleanupJob.completedRetention - 1),
                expiresAt: now.addingTimeInterval(-1)
            )
            for draft in [active, expired, completed, oldCompletion] {
                try await draft.create(on: app.db)
            }
            try await SignupVerificationChallenge(
                signupDraftID: expired.requireID(),
                type: .email,
                destinationHash: "destination",
                codeHash: "code",
                resendAfter: now,
                expiresAt: now
            ).create(on: app.db)
            try await UsernameReservation(
                signupDraftID: expired.requireID(), username: "reserved", usernameNormalized: "reserved", expiresAt: now
            ).create(on: app.db)

            let deleted = try await SignupDraftCleanupJob.run(on: app, now: now)
            XCTAssertEqual(deleted, 2)
            let retained = try await SignupDraft.query(on: app.db).all()
            XCTAssertEqual(Set(retained.map(\.draftToken)), ["active", "completed"])
            let challenges = try await SignupVerificationChallenge.query(on: app.db).count()
            XCTAssertEqual(challenges, 0)
            let reservations = try await UsernameReservation.query(on: app.db).count()
            XCTAssertEqual(reservations, 0)
            let deletedAgain = try await SignupDraftCleanupJob.run(on: app, now: now)
            XCTAssertEqual(deletedAgain, 0)
        } catch {
            try await app.asyncShutdown()
            throw error
        }
        try await app.asyncShutdown()
    }

    func testCleanupRemovesAbandonedUploadAndKeepsCommittedPhoto() async throws {
        let app = try await makeApp()
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = LocalStorageService(uploadsDirectory: directory.path, baseURL: "http://localhost")
        app.storageService = storage
        do {
            let now = Date()
            let draftID = UUID()
            let abandoned = MediaKeyBuilder.profilePhotoKey(draftId: draftID, contentType: .jpeg)
            let committed = MediaKeyBuilder.profilePhotoKey(draftId: draftID, contentType: .jpeg)
            let activeID = UUID()
            let pending = MediaKeyBuilder.profilePhotoKey(draftId: activeID, contentType: .jpeg)
            try await SignupDraft(
                id: activeID, draftToken: "active", currentStep: "profile_photo",
                lastInteractedAt: now, expiresAt: now.addingTimeInterval(3600)
            ).create(on: app.db)
            try await PhotoOwnerFixture(key: committed).create(on: app.db)
            for (id, key) in [(draftID, abandoned), (draftID, committed), (activeID, pending)] {
                try storage.storeData(Data([1]), forKey: key)
                try await SignupDraftUpload(draftID: id, objectKey: key, deleteAfter: now)
                    .create(on: app.db)
            }

            _ = try await SignupDraftCleanupJob.run(on: app, now: now)
            let queued = try await SignupDraftUpload.query(on: app.db).all()
            XCTAssertEqual(queued.map(\.objectKey), [pending])
            XCTAssertFalse(FileManager.default.fileExists(atPath: directory.appendingPathComponent(abandoned).path))
            XCTAssertTrue(FileManager.default.fileExists(atPath: directory.appendingPathComponent(committed).path))
            XCTAssertTrue(FileManager.default.fileExists(atPath: directory.appendingPathComponent(pending).path))
        } catch {
            try await app.asyncShutdown()
            throw error
        }
        try await app.asyncShutdown()
    }

    private final class PhotoOwnerFixture: Model, @unchecked Sendable {
        static let schema = User.schema
        @ID(key: .id) var id: UUID?
        @Field(key: "profile_photo_key") var key: String

        init() {}
        init(key: String) { self.key = key }
    }

    private func makeApp() async throws -> Application {
        let app = try await Application.make(.testing)
        do {
            app.databases.use(.sqlite(.memory), as: .sqlite)
            app.migrations.add(CreateSignupDraft())
            app.migrations.add(AddFashionInterestsToSignupDraftAndUser())
            app.migrations.add(AddTermsPrivacyAcceptanceToSignupDraftAndUser())
            app.migrations.add(CreateSignupVerificationChallenge())
            app.migrations.add(CreateUsernameReservation())
            app.migrations.add(CreateSignupDraftUpload())
            // The acceptance migration also updates the users table.
            try await app.db.schema(User.schema).id().field("profile_photo_key", .string).create()
            try await app.autoMigrate()
            app.middleware.use(ErrorMiddleware())
            try app.register(collection: AuthController())
            return app
        } catch {
            try await app.asyncShutdown()
            throw error
        }
    }

    private func assertResume(
        _ app: Application, id: UUID, credential: String, outcome: String, step: String? = nil
    ) async throws {
        try await app.test(.POST, "/auth/signup/resume", beforeRequest: { request in
            request.headers.replaceOrAdd(name: SignupDraftAccess.credentialHeader, value: credential)
            try request.content.encode(SignupDraftResumeRequest(draftId: id))
        }, afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(SignupDraftResumeResponse.self)
            XCTAssertEqual(payload.outcome, outcome)
            XCTAssertEqual(payload.currentStep, step)
        })
    }
}
