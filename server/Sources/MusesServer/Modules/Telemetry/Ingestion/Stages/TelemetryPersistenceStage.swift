import Foundation
import Vapor

struct TelemetryPersistenceStage {
    func ingest(_ event: AnalyticsEvent, on app: Application) async throws {
        try await app.telemetryService.ingest(event)
    }
}
