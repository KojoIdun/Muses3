import NIOSSL // Required for TLS support if needed in future production deployments
import Fluent // Fluent ORM for database models and migrations
import FluentPostgresDriver // PostgreSQL driver used by Fluent
import Leaf // Template engine (installed but unused for our API slice)
import Vapor // Core Vapor framework

/// This function runs during server startup and configures
/// databases, migrations, middleware, and routes.
public func configure(_ app: Application) async throws {
    let config = try AppConfig.load(from: app.environment)

    // MARK: Database Configuration

    /// Register PostgreSQL as the database driver.
    /// This connects Vapor to the `muses` database you created earlier.
    // MARK: - Read environment variables separately
// These lines isolate the optional logic so the Swift type-checker
// does not have to resolve everything inside one giant expression.

app.http.server.configuration.hostname = config.server.hostname // Bind host is now environment-aware so production can avoid exposing all interfaces by default.
app.http.server.configuration.port = config.server.port // Bind port is now centralized in AppConfig so deployment-time overrides stay explicit.


// MARK: - Create Postgres configuration
// This struct stores all database connection parameters.
// Creating it separately dramatically reduces compiler type-checking complexity.

let postgresConfig = SQLPostgresConfiguration(
    hostname: config.database.hostname,
    port: config.database.port,
    username: config.database.username,
    password: config.database.password,
    database: config.database.database,
    tls: config.database.tls // TLS policy is now environment-aware and defaults to being required in production.
)


// MARK: - Register database with Vapor
// Fluent will now use this configuration to open database connections.

app.databases.use(
    .postgres(configuration: postgresConfig),
    as: .psql
)   


    // MARK: Migrations

    /// Register migrations that define the database schema
    /// for the authentication slice.
    app.migrations.add(CreateUser())
    app.migrations.add(CreateSession())
    app.migrations.add(CreateVerificationCode())
    app.migrations.add(CreateSignupDraft())
    app.migrations.add(AddSignupFieldsToUser())
    app.migrations.add(CreateSignupVerificationChallenge())
    app.migrations.add(CreateUsernameReservation()) // Adds the temporary username reservation table used by the signup username-check step.
    app.migrations.add(AddFashionInterestsToSignupDraftAndUser()) // Adds fashion-interest draft/user columns for the signup interests step.
    app.migrations.add(AddTermsPrivacyAcceptanceToSignupDraftAndUser()) // Adds explicit legal acceptance boolean required by profile-photo/guidelines finalization.

    // MARK: Views (Leaf)

    /// Leaf is installed but unused for the API backend.
    /// Keeping it enabled does not affect API performance.
    app.views.use(.leaf)

    try await MigrationRunner.runMigrations(app: app)

    // MARK: Routes

    /// Registers all HTTP routes (ex: /auth/login).
    try routes(app)
}
