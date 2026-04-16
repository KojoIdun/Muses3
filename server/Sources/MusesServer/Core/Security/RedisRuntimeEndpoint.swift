import Foundation

struct RedisRuntimeEndpoint: Hashable, Sendable {
    let host: String
    let port: Int
    let username: String?
    let password: String?
    let database: Int
    let connectTimeout: TimeInterval
    let readTimeout: TimeInterval
    let writeTimeout: TimeInterval

    static let defaultConnectTimeout: TimeInterval = 2
    static let defaultReadTimeout: TimeInterval = 2
    static let defaultWriteTimeout: TimeInterval = 2

    init(
        host: String,
        port: Int,
        username: String?,
        password: String?,
        database: Int,
        connectTimeout: TimeInterval = defaultConnectTimeout,
        readTimeout: TimeInterval = defaultReadTimeout,
        writeTimeout: TimeInterval = defaultWriteTimeout
    ) {
        self.host = host
        self.port = port
        self.username = username
        self.password = password
        self.database = database
        self.connectTimeout = max(0.1, connectTimeout)
        self.readTimeout = max(0.1, readTimeout)
        self.writeTimeout = max(0.1, writeTimeout)
    }

    static func parse(
        url rawURL: String,
        connectTimeout: TimeInterval = defaultConnectTimeout,
        readTimeout: TimeInterval = defaultReadTimeout,
        writeTimeout: TimeInterval = defaultWriteTimeout
    ) throws -> RedisRuntimeEndpoint {
        guard let components = URLComponents(string: rawURL) else {
            throw RedisRuntimeClientError.invalidURL(rawURL)
        }

        let scheme = components.scheme?.lowercased() ?? ""
        guard scheme == "redis" else {
            throw RedisRuntimeClientError.unsupportedScheme(scheme)
        }

        guard let host = components.host, host.isEmpty == false else {
            throw RedisRuntimeClientError.missingHost
        }

        let port = components.port ?? 6379
        if port <= 0 {
            throw RedisRuntimeClientError.invalidPort(port)
        }

        let user = components.user?.trimmingCharacters(in: .whitespacesAndNewlines)
        let password = components.password?.trimmingCharacters(in: .whitespacesAndNewlines)

        let path = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let database = Int(path) ?? 0
        if database < 0 {
            throw RedisRuntimeClientError.invalidDatabase(database)
        }

        return RedisRuntimeEndpoint(
            host: host,
            port: port,
            username: user?.isEmpty == true ? nil : user,
            password: password?.isEmpty == true ? nil : password,
            database: database,
            connectTimeout: connectTimeout,
            readTimeout: readTimeout,
            writeTimeout: writeTimeout
        )
    }
}
