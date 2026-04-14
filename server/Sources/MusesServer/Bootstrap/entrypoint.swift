import Vapor
import Logging
import NIOCore
import NIOPosix

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

@main
enum Entrypoint {
    static func main() async {
        do {
            var env = try Environment.detect()
            try LoggingSystem.bootstrap(from: &env)

            let app = try await Application.make(env)

            // This attempts to install NIO as the Swift Concurrency global executor.
            // You can enable it if you'd like to reduce the amount of context switching between NIO and Swift Concurrency.
            // Note: this has caused issues with some libraries that use `.wait()` and cleanly shutting down.
            // If enabled, you should be careful about calling async functions before this point as it can cause assertion failures.
            // let executorTakeoverSuccess = NIOSingletons.unsafeTryInstallSingletonPosixEventLoopGroupAsConcurrencyGlobalExecutor()
            // app.logger.debug("Tried to install SwiftNIO's EventLoopGroup as Swift's global concurrency executor", metadata: ["success": .stringConvertible(executorTakeoverSuccess)])

            do {
                try await configure(app)
                try await app.execute()
            } catch {
                app.logger.report(error: error)
                if isMissingDatabaseRoleError(error) {
                    app.logger.critical(
                        "Database role is missing. Set DATABASE_USERNAME to an existing PostgreSQL role or create the role before running migrations.",
                        metadata: [
                            "hint": "create role and db: createuser --pwprompt <role> && createdb -O <role> <database>",
                            "database_username": .string(Environment.get("DATABASE_USERNAME") ?? "admin")
                        ]
                    )
                }
                if isMissingTableOwnerError(error) {
                    app.logger.critical(
                        "Migration failed because the connecting role does not own the target table. Transfer table ownership to the connecting role before running migrations.",
                        metadata: [
                            "hint": "run as a PostgreSQL superuser: ALTER TABLE <table> OWNER TO <role>;",
                            "database_username": .string(Environment.get("DATABASE_USERNAME") ?? "admin")
                        ]
                    )
                }
                try? await app.asyncShutdown()
                exit(1)
            }
            try await app.asyncShutdown()
        } catch {
            print("Fatal startup error: \(error)")
            exit(1)
        }
    }

    private static func isMissingTableOwnerError(_ error: any Error) -> Bool {
        // sqlState 42501 = insufficient_privilege. The "must be owner of table" message confirms the
        // failure is specifically about ALTER TABLE ownership, not some other privilege check.
        let description = String(reflecting: error).lowercased()
        return description.contains("sqlstate: 42501") && description.contains("must be owner of table")
    }

    private static func isMissingDatabaseRoleError(_ error: any Error) -> Bool {
        // PSQLError.description is intentionally generic to prevent data leakage.
        // The full server info (including sqlState) is only in debugDescription, which
        // String(reflecting:) surfaces — matching the format the connection pool uses to log.
        let description = String(reflecting: error).lowercased()
        return description.contains("sqlstate: 28000") && description.contains("role") && description.contains("does not exist")
    }
}
