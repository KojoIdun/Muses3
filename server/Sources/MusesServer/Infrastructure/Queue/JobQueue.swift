import Vapor // Needed for Application and concurrency primitives.

/// Simple in-process job queue.
/// In production this can be swapped with Redis, RabbitMQ, SQS, etc.
struct JobQueue {

    let app: Application // Application reference so jobs can access global services.

    /// Enqueue a job for asynchronous execution.
    func enqueue(_ job: EmailVerificationJob) { // Accepts email verification jobs for background execution.

        Task.detached { // Detached task ensures job runs independently of request lifecycle.

            do {

                try await job.run(on: app) // Execute job using application services.

            } catch {

                app.logger.error("Email job failed: \(error)") // Log failure for debugging or retry systems.

            }
        }
    }
}