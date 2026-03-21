import Foundation

struct SamplingPolicy: Sendable {
    let sampleRate: Double

    init(sampleRate: Double = 1.0) {
        self.sampleRate = sampleRate
    }

    func shouldAccept() -> Bool {
        sampleRate >= 1.0 || Double.random(in: 0...1) <= sampleRate
    }

    static let always = SamplingPolicy(sampleRate: 1)
}
