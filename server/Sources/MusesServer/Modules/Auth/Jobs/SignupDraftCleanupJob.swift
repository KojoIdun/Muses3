import Fluent
import Vapor

enum SignupDraftCleanupJob {
    static let completedRetention: TimeInterval = 24 * 60 * 60
    private static let batchSize = 100

    static func run(on app: Application, now: Date = Date()) async throws -> Int {
        let database = app.db
        let completionCutoff = now.addingTimeInterval(-completedRetention)
        let candidates = try await SignupDraft.query(on: database)
            .group(.or) { candidates in
                candidates.filter(\.$status ~~ [.expired, .cancelled])
                candidates.group(.and) {
                    $0.filter(\.$status != .completed).filter(\.$expiresAt <= now)
                }
                candidates.group(.and) {
                    $0.filter(\.$status == .completed).filter(\.$lastInteractedAt <= completionCutoff)
                }
            }
            .sort(\.$expiresAt)
            .limit(batchSize)
            .all()

        var deleted = 0
        for candidate in candidates {
            let id = try candidate.requireID()
            let removed = try await database.transaction { transaction in
                guard let draft = try await SignupDraftAccess.load(id, on: transaction, lock: true) else {
                    return false
                }
                let eligible = draft.status == .completed
                    ? draft.lastInteractedAt <= completionCutoff
                    : !SignupDraftAccess.isActive(draft, at: now)
                guard eligible else { return false }

                if let key = draft.profilePhotoUploadKey,
                   MediaKeyBuilder.isValidProfilePhotoKey(key, draftId: id),
                   try await SignupDraftUpload.query(on: transaction).filter(\.$objectKey == key).first() == nil {
                    // Drafts created before upload tracking may still hold an attached upload key.
                    try await SignupDraftUpload(draftID: id, objectKey: key, deleteAfter: now)
                        .create(on: transaction)
                }
                try await draft.delete(on: transaction)
                return true
            }
            if removed { deleted += 1 }
        }

        try await removeAbandonedUploads(on: app, now: now)
        app.logger.info("signup.draft_cleanup.completed", metadata: ["drafts_deleted": .stringConvertible(deleted)])
        return deleted
    }

    private static func removeAbandonedUploads(on app: Application, now: Date) async throws {
        guard let storage = app.storageService else { return }
        let uploads = try await SignupDraftUpload.query(on: app.db)
            .join(SignupDraft.self, on: \SignupDraftUpload.$draftID == \SignupDraft.$id, method: .left)
            .filter(SignupDraft.self, \.$id, .equal, nil)
            .filter(\.$deleteAfter <= now)
            .sort(\.$deleteAfter)
            .limit(batchSize)
            .all()

        for upload in uploads {
            do {
                let hasOwner = try await User.query(on: app.db).filter(\.$profilePhotoKey == upload.objectKey).first() != nil
                if !hasOwner {
                    try await storage.deleteObject(key: upload.objectKey)
                }
                try await upload.delete(on: app.db)
            } catch {
                // Move a failing object behind the rest of the queue and retry it later.
                upload.deleteAfter = now.addingTimeInterval(60 * 60)
                try await upload.save(on: app.db)
                app.logger.warning("signup.draft_cleanup.upload_retry")
            }
        }
    }
}

struct SignupDraftCleanupLifecycle: LifecycleHandler {
    private enum TaskKey: StorageKey {
        typealias Value = Task<Void, Never>
    }

    func didBoot(_ application: Application) throws {
        guard application.environment != .testing, application.storage[TaskKey.self] == nil else { return }
        application.storage[TaskKey.self] = Task {
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(3600))
                } catch {
                    break
                }
                do {
                    _ = try await SignupDraftCleanupJob.run(on: application)
                } catch {
                    application.logger.error("signup.draft_cleanup.failed")
                }
            }
        }
    }

    func shutdown(_ application: Application) {
        application.storage[TaskKey.self]?.cancel()
        application.storage[TaskKey.self] = nil
    }
}
