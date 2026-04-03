import Vapor

struct ComplianceRetentionLifecycle: LifecycleHandler {
    func didBoot(_ application: Application) throws {
        ComplianceRetentionScheduler.start(on: application)
    }

    func shutdown(_ application: Application) {
        ComplianceRetentionScheduler.stop(on: application)
    }
}
