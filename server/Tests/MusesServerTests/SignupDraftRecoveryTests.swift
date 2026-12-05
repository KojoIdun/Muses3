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

            draft.status = .completed
            try await draft.save(on: app.db)
            try await assertResume(app, id: id, credential: "resume-token", outcome: "completed")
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

            let deleted = try await SignupDraftCleanupJob.run(on: app, now: now)
            XCTAssertEqual(deleted, 2)
            let retained = try await SignupDraft.query(on: app.db).all()
            XCTAssertEqual(Set(retained.map(\.draftToken)), ["active", "completed"])
            let challenges = try await SignupVerificationChallenge.query(on: app.db).count()
            XCTAssertEqual(challenges, 0)
            let deletedAgain = try await SignupDraftCleanupJob.run(on: app, now: now)
            XCTAssertEqual(deletedAgain, 0)
        } catch {
            try await app.asyncShutdown()
            throw error
        }
        try await app.asyncShutdown()
    }

    private func makeApp() async throws -> Application {
        let app = try await Application.make(.testing)
        do {
            app.databases.use(.sqlite(.memory), as: .sqlite)
            app.migrations.add(CreateSignupDraft())
            app.migrations.add(AddTermsPrivacyAcceptanceToSignupDraftAndUser())
            app.migrations.add(CreateSignupVerificationChallenge())
            app.migrations.add(CreateSignupDraftUpload())
            // The acceptance migration also updates the users table.
            try await app.db.schema(User.schema).id().create()
            try await app.autoMigrate()
            app.post("resume-signup", use: SignupDraftResume.status)
            return app
        } catch {
            try await app.asyncShutdown()
            throw error
        }
    }

    private func assertResume(
        _ app: Application, id: UUID, credential: String, outcome: String, step: String? = nil
    ) async throws {
        try await app.testing().test(.POST, "/resume-signup", beforeRequest: { request in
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
