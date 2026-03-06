import Foundation // Needed for Date comparisons when determining expiration.
import Fluent // Needed to run database queries that delete expired verification codes.
import Vapor // Needed for Vapor application lifecycle and async job execution.

/// Background job responsible for removing expired verification codes
/// from the database so the table does not grow indefinitely.
///
/// Why this job exists:
/// - Expired codes are useless after their TTL.
/// - Removing them reduces DB size.
/// - Reduces lookup time when verifying codes.
/// - Prevents large tables during high signup traffic.
struct VerificationCleanupJob {

    /// Deletes expired verification codes.
    ///
    /// This job should run periodically (for example every 10 minutes).
    static func run(app: Application) async throws {

        // Current server time used to compare expiration timestamps.
        let now = Date()

        // Query all verification codes whose expiration timestamp
        // has passed the current time.
        let expiredCodes = try await VerificationCode.query(on: app.db)
            .filter(\.$expiresAt < now)
            .all()

        // Iterate through expired records and delete them.
        for code in expiredCodes {

            // Delete removes the row from the database.
            try await code.delete(on: app.db)
        }

        // Optional logging for observability.
        app.logger.info("VerificationCleanupJob removed \(expiredCodes.count) expired codes.")
    }
}