import Foundation
import Vapor

protocol CorrelatedWorker: Sendable {
    var workerName: String { get }
}

extension CorrelatedWorker {
    func makeCorrelationContext() -> CorrelationContext {
        CorrelationContext.worker(named: workerName)
    }

    func makeLogContext() -> LogContext {
        let correlation = makeCorrelationContext()
        return LogContext(requestID: correlation.requestID, traceID: correlation.traceID, workerName: workerName)
    }
}
