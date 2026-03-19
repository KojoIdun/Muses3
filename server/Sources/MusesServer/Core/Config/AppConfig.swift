import FluentPostgresDriver
import NIOSSL
import Vapor

struct AppConfig {

    struct Server {
        let hostname: String
        let port: Int
    }

    struct Database {
        let hostname: String
        let port: Int
        let username: String
        let password: String
        let database: String
        let tls: SQLPostgresConfiguration.TLS
    }

    enum SMSProvider: String {
        case development
        case twilio
    }

    let server: Server
    let database: Database
    let smsProvider: SMSProvider

    static func load(from environment: Vapor.Environment) throws -> AppConfig {
        let isProduction = environment == .production

        let serverHost = Environment.get("SERVER_HOST")
            ?? (isProduction ? "127.0.0.1" : "0.0.0.0")
        let serverPort = Environment.get("SERVER_PORT").flatMap(Int.init) ?? 8080

        let dbHost = Environment.get("DATABASE_HOST") ?? "127.0.0.1"
        let dbPort = Environment.get("DATABASE_PORT")
            .flatMap(Int.init) ?? SQLPostgresConfiguration.ianaPortNumber
        let dbUsername = Environment.get("DATABASE_USERNAME") ?? "kashk"
        let dbPassword = Environment.get("DATABASE_PASSWORD") ?? ""
        let dbName = Environment.get("DATABASE_NAME") ?? "muses"

        let requireDatabaseTLS = Environment.get("DATABASE_REQUIRE_TLS")
            .map { ["1", "true", "yes"].contains($0.lowercased()) }
            ?? isProduction

        if isProduction {
            guard dbPassword.isEmpty == false else {
                throw Abort(.internalServerError, reason: "DATABASE_PASSWORD must be configured in production.")
            }
        }

        let smsProvider = SMSProvider(
            rawValue: Environment.get("SMS_PROVIDER")?.lowercased() ?? SMSProvider.development.rawValue
        ) ?? .development

        if isProduction, smsProvider == .development {
            throw Abort(.internalServerError, reason: "SMS_PROVIDER=development is not allowed in production.")
        }

        return AppConfig(
            server: Server(
                hostname: serverHost,
                port: serverPort
            ),
            database: Database(
                hostname: dbHost,
                port: dbPort,
                username: dbUsername,
                password: dbPassword,
                database: dbName,
                tls: requireDatabaseTLS ? .prefer(try .init(configuration: .clientDefault)) : .disable
            ),
            smsProvider: smsProvider
        )
    }
}
