import Foundation
import Vapor

protocol CorrelatedWorker: Sendable {
    var workerName: String { get }
}

extension CorrelatedWorker {
    func makeCorrelationContext(jobID: String? = nil) -> CorrelationContext {
        CorrelationContext.worker(named: jobID.map { "\(workerName):\($0)" } ?? workerName)
    }

    func makeLogContext(jobID: String? = nil) -> LogContext {
        let correlation = makeCorrelationContext(jobID: jobID)
        var metadata: [String: String] = [:]
        if let jobID { metadata["job_id"] = jobID }
        return LogContext(requestID: correlation.requestID, traceID: correlation.traceID, workerName: workerName, metadata: metadata)
    }

    func recordWorkerLifecycle(on app: Application, stage: String, jobID: String? = nil, metadata: [String: String] = [:], severity: TelemetrySeverity = .info) async {
        let correlation = makeCorrelationContext(jobID: jobID)
        var payload = metadata
        if let jobID { payload["job_id"] = jobID }
        payload["worker_name"] = workerName
        await Observability.recordTelemetry(on: app, registry: ModuleObservability.telemetry, eventName: "worker.\(stage)", severity: severity, correlation: correlation, metadata: payload)
    }

    func recordWorkerAudit(on app: Application, action: String, jobID: String? = nil, metadata: [String: String] = [:]) async {
        let correlation = makeCorrelationContext(jobID: jobID)
        var payload = metadata
        if let jobID { payload["job_id"] = jobID }
        await Observability.recordAudit(on: app, action: action, correlation: correlation, metadata: payload)
    }
}
