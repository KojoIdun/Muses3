import NIOSSL // Required for TLS support if needed in future production deployments
import Fluent // Fluent ORM for database models and migrations
import FluentPostgresDriver // PostgreSQL driver used by Fluent
import Leaf // Template engine (installed but unused for our API slice)
import Vapor // Core Vapor framework

/// This function runs during server startup and configures
/// databases, migrations, middleware, and routes.
public func configure(_ app: Application) async throws {

    // MARK: Global Middleware

    /// Global middleware order matters:
    /// 1) request id first so everything downstream can correlate logs/errors,
    /// 2) logging context so downstream loggers inherit request metadata,
    /// 3) error middleware so route/service errors become stable JSON responses.
    app.middleware.use(RequestIDMiddleware())
    app.middleware.use(LoggingContextMiddleware())
    app.middleware.use(ErrorMiddleware())

    // MARK: Database Configuration

    /// Register PostgreSQL as the database driver.
    /// This connects Vapor to the `muses` database you created earlier.
    // MARK: - Read environment variables separately
// These lines isolate the optional logic so the Swift type-checker
// does not have to resolve everything inside one giant expression.

app.http.server.configuration.hostname = "0.0.0.0" // This changes the bind address from local-only to all network interfaces so your phone can connect.
app.http.server.configuration.port = 8080 // This keeps the API reachable on port 8080, which your iPhone client will call.

// Database host (default: localhost for local development)
let hostname = Environment.get("DATABASE_HOST") ?? "127.0.0.1"

// Database port (default: PostgreSQL standard port 5432)
let port = Environment.get("DATABASE_PORT")
    .flatMap { Int($0) } ?? SQLPostgresConfiguration.ianaPortNumber

// Database username (local postgres user)
let username = Environment.get("DATABASE_USERNAME") ?? "kashk"

// Database password (empty for local development if none set)
let password = Environment.get("DATABASE_PASSWORD") ?? ""

// Database name
let database = Environment.get("DATABASE_NAME") ?? "muses"


// MARK: - Create Postgres configuration
// This struct stores all database connection parameters.
// Creating it separately dramatically reduces compiler type-checking complexity.

let postgresConfig = SQLPostgresConfiguration(
    hostname: hostname,
    port: port,
    username: username,
    password: password,
    database: database,
    tls: .disable // TLS disabled for local development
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
    app.migrations.add(CreateObservabilityErrorPlatformSchema()) // Builds the canonical observability, analytics, tracing, audit, and error schema for fresh environments.

    registerServices(app)

    app.middleware.use(RequestIDMiddleware())
    app.middleware.use(AuthenticatedActorMiddleware())
    app.middleware.use(LoggingContextMiddleware())
    app.middleware.use(TrackingMiddleware())
    app.middleware.use(ErrorCaptureMiddleware())

    // MARK: Views (Leaf)

    /// Leaf is installed but unused for the API backend.
    /// Keeping it enabled does not affect API performance.
    app.views.use(.leaf)

    try await MigrationRunner.runMigrations(app: app)

    // MARK: Routes

    /// Registers all HTTP routes (ex: /auth/login).
    try routes(app)
}
