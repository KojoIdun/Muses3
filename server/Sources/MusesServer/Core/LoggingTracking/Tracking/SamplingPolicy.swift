import Foundation

struct SamplingPolicy {
    let sampleRate: Double
    func shouldAccept() -> Bool { Double.random(in: 0...1) <= sampleRate }
    static let always = SamplingPolicy(sampleRate: 1)
}
