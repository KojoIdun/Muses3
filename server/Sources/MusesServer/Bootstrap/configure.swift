import Fluent // Fluent ORM for database models and migrations
import FluentPostgresDriver // PostgreSQL driver used by Fluent
import Leaf // Template engine (installed but unused for our API slice)
import NIOSSL
import Vapor // Core Vapor framework

/// This function runs during server startup and configures
/// databases, migrations, middleware, and routes.
public func configure(_ app: Application) async throws {
    let jwtStartupValidationMode: JWTManager.StartupValidationMode
    switch AppConfig.Auth.JWT.startupValidationMode {
    case .off:
        jwtStartupValidationMode = .off
    case .warn:
        jwtStartupValidationMode = .warn
    case .fail:
        jwtStartupValidationMode = .fail
    }
    try JWTManager.validateConfigurationAtStartup(
        mode: jwtStartupValidationMode,
        logger: app.logger
    )
    FieldEncryptionService.validateConfiguration(app: app)

    // MARK: Global Middleware
    /// Global middleware order matters:
    /// 1) request id first so everything downstream can correlate logs/errors,
    /// 2) logging context so downstream loggers inherit request metadata,
    /// 3) error middleware so route/service errors become stable JSON responses,
    /// 4) request trace persistence runs inside the error wrapper so both success
    ///    and failure paths can be recorded.
    app.middleware.use(CORSMiddleware())
    app.middleware.use(GlobalRateLimitMiddleware())
    app.middleware.use(JWTAccessTokenAuthMiddleware())
    app.middleware.use(SessionTokenAuthMiddleware())
    // Internal actor-header middleware is disabled by default and requires explicit secret opt-in.
    // This keeps public traffic from authenticating via spoofed x-actor headers.
    app.middleware.use(AuthenticatedActorMiddleware())
    app.middleware.use(RequestIDMiddleware())
    app.middleware.use(SecurityHeadersMiddleware())
    app.middleware.use(LoggingContextMiddleware())
    app.middleware.use(ErrorMiddleware())
    app.middleware.use(RequestTraceMiddleware())

    // MARK: Database Configuration
    /// Register PostgreSQL as the database driver.
    /// This connects Vapor to the `muses` database you created earlier.
    app.http.server.configuration.hostname = "0.0.0.0"
    app.http.server.configuration.port = 8080
    app.routes.defaultMaxBodySize = "10mb" // Allow telemetry batch payloads without triggering HTTP 413 for normal client flush windows.

    let hostname = Environment.get("DATABASE_HOST") ?? "127.0.0.1"
    let port =
        Environment.get("DATABASE_PORT")
        .flatMap(Int.init)
        ?? SQLPostgresConfiguration.ianaPortNumber
    let username = Environment.get("DATABASE_USERNAME") ?? "admin"
    let password = Environment.get("DATABASE_PASSWORD") ?? ""
    let database = Environment.get("DATABASE_NAME") ?? "muses"

    // Validate critical production credentials at startup.
    // Use DATABASE_TLS_ENABLED=true and set a real JWT_SIGNING_SECRET in every production deployment.
    if app.environment == .production {
        if password.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            app.logger.critical("DATABASE_PASSWORD is empty — production deployment requires an explicit password.", metadata: ["startup_check": "database_password"])
        }
        let jwtSecret = AppConfig.Auth.JWT.activeSigningSecret
        if jwtSecret == "dev-signing-secret-change-me" {
            app.logger.critical("JWT_SIGNING_SECRET is set to the dev placeholder — replace it before serving production traffic.", metadata: ["startup_check": "jwt_signing_secret"])
        }
    }

    let tlsEnabled = Environment.get("DATABASE_TLS_ENABLED")?.lowercased() == "true"
    let postgresTLS: TLSConfiguration = .makeClientConfiguration()
    let postgresTLSContext = try NIOSSLContext(configuration: postgresTLS)
    let postgresConfig = SQLPostgresConfiguration(
        hostname: hostname,
        port: port,
        username: username,
        password: password,
        database: database,
        tls: tlsEnabled ? .require(postgresTLSContext) : .disable
    )

    app.databases.use(
        .postgres(configuration: postgresConfig),
        as: .psql
    )

    // MARK: Migrations
    /// Register migrations that define the database schema for the current
    /// authentication and observability slices.
    app.migrations.add(CreateUser())
    app.migrations.add(CreateSession())
    app.migrations.add(AddSessionSecurityColumns())
    app.migrations.add(AddSessionMetadataColumns())
    app.migrations.add(CreateRefreshTokenFamily())
    app.migrations.add(AddRefreshTokenLookupHashToFamily())
    app.migrations.add(CreateSessionAuditRecord())
    app.migrations.add(CreateVerificationCode())
    app.migrations.add(CreateSignupDraft())
    app.migrations.add(AddSignupFieldsToUser())
    app.migrations.add(CreateSignupVerificationChallenge())
    app.migrations.add(CreateUsernameReservation()) // Adds the temporary username reservation table used by the signup username-check step.
    app.migrations.add(AddFashionInterestsToSignupDraftAndUser()) // Adds fashion-interest draft/user columns for the signup interests step.
    app.migrations.add(AddTermsPrivacyAcceptanceToSignupDraftAndUser()) // Adds explicit legal acceptance boolean required by profile-photo/guidelines finalization.
    app.migrations.add(AddEncryptedPIIColumnsToUsers())
    app.migrations.add(AddBioToUsers()) // Adds bio text column for profile headers.
    app.migrations.add(CreateProfile()) // Creates the profiles table (one per user, user_id FK).
    app.migrations.add(CreateProfileMetrics()) // Creates the profile_metrics table (follower/following/friend counts, scores).
    app.migrations.add(CreateProfileTabPreference()) // Creates the profile_tab_preferences table (user-customizable tab ordering).
    app.migrations.add(CreateDevicePushToken())
    app.migrations.add(CreateRBACModels())
    app.migrations.add(BackfillDefaultUserRoles())
    app.migrations.add(CreateIncidentAndDeploymentTables())
    app.migrations.add(AddIncidentLifecycleColumns())
    app.migrations.add(AddIntegrityHashColumnsToOperations())
    app.migrations.add(CreateTelemetryEventStream())
    app.migrations.add(CreateTelemetryIngestionAttempt())
    app.migrations.add(AddClientCatalogVersionToTelemetryIngestionAttempt())
    app.migrations.add(AddCatalogVersionStatusToTelemetryIngestionAttempt())
    app.migrations.add(AddServerCatalogVersionToTelemetryIngestionAttempt())
    app.migrations.add(CreateTelemetryCatalogTables())
    app.migrations.add(CreateAuditLog())
    app.migrations.add(CreateRequestTrace())
    app.migrations.add(CreateErrorEvent())
    app.migrations.add(CreateObservabilityErrorPlatformSchema())

    registerServices(app)

    // MARK: Storage (S3)
    //
    // Initialize S3StorageService only when credentials are present.
    // In dev/test environments without AWS credentials the service is nil and media
    // features degrade gracefully (profile photo URLs return nil instead of crashing).
    //
    // Required env vars: AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY, S3_BUCKET_NAME, S3_REGION
    // Optional env var:  S3_ENDPOINT (for non-AWS S3-compatible providers like R2 or MinIO)
    let awsKeyID = AppConfig.Storage.awsAccessKeyID
    let awsSecret = AppConfig.Storage.awsSecretAccessKey
    if awsKeyID.isEmpty || awsSecret.isEmpty {
        app.logger.warning("S3 credentials not configured — media upload/download will be unavailable. Set AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY to enable.")
    } else {
        app.s3Storage = S3StorageService(
            accessKeyID: awsKeyID,
            secretAccessKey: awsSecret,
            region: AppConfig.Storage.s3Region,
            bucket: AppConfig.Storage.s3Bucket,
            endpoint: AppConfig.Storage.s3Endpoint
        )
        app.lifecycle.use(S3StorageLifecycle()) // Ensures AWSClient shuts down cleanly with the app.
        app.logger.info("S3StorageService initialized.", metadata: [
            "bucket": .string(AppConfig.Storage.s3Bucket),
            "region": .string(AppConfig.Storage.s3Region),
            "custom_endpoint": .string(AppConfig.Storage.s3Endpoint ?? "none (AWS)")
        ])
    }

    // MARK: Views (Leaf)

    /// Leaf is installed but unused for the API backend.
    /// Keeping it enabled does not affect API performance.
    app.views.use(.leaf)

    try await MigrationRunner.runMigrations(app: app)

    // MARK: Routes

    /// Registers all HTTP routes (ex: /auth/login).
    try routes(app)
}
