<<<<<<< codex/audit-subsystems-for-duplicates-in-architecture
struct SamplingPolicy: Sendable {
    let sampleRate: Double

    init(sampleRate: Double = 1.0) {
        self.sampleRate = sampleRate
    }

    func shouldKeep(eventNamed _: String) -> Bool {
        sampleRate >= 1.0 || Double.random(in: 0...1) <= sampleRate
    }
=======
import Foundation

struct SamplingPolicy {
    let sampleRate: Double
    func shouldAccept() -> Bool { Double.random(in: 0...1) <= sampleRate }
    static let always = SamplingPolicy(sampleRate: 1)
>>>>>>> ArchitectureRestructuring
}
