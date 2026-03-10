import Fluent // Needed because this file registers Fluent migrations and triggers automatic migration execution.
import Vapor // Needed because Application is the central object that owns the migration registry and logger.

/// Central migration runner for the server.
///
/// Responsibilities:
/// - execute pending migrations during startup
/// - avoid duplicate migration execution logic spread across bootstrap files
/// - log migration start and completion for easier debugging
///
/// Important:
/// - Fluent tracks applied migrations internally
/// - calling autoMigrate() on startup does NOT recreate tables every time
/// - it only applies migrations that have not been applied yet
struct MigrationRunner { // Namespace type keeps migration execution centralized and avoids free-function sprawl.

    /// Runs all pending migrations that were already registered on `app.migrations`.
    ///
    /// - Parameter app: The Vapor application whose migration registry should be executed.
    static func runMigrations(app: Application) async throws { // Async because Fluent migration execution is asynchronous.

        app.logger.info("Running pending database migrations...") // Log start so startup issues are easier to trace in terminal output.

        try await app.autoMigrate() // Fluent checks its migration history table and only applies migrations that have not run yet.

        app.logger.info("Database migrations completed.") // Log completion so it is obvious when schema startup work is finished.
    }
}