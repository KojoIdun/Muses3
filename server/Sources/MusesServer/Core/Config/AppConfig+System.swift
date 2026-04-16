import Foundation
import Vapor

extension AppConfig {
    enum System {
        static var minimumClientVersion: String {
            normalizedString(Environment.get("MIN_CLIENT_VERSION")) ?? "1.0.0"
        }
        static var latestClientVersion: String {
            normalizedString(Environment.get("LATEST_CLIENT_VERSION")) ?? "1.0.0"
        }
        static var isForceUpdateEnabled: Bool {
            normalizedString(Environment.get("FORCE_UPDATE_ENABLED"))?.lowercased() == "true"
        }
    }
}
