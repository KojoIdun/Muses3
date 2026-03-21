struct SamplingPolicy: Sendable {
    let sampleRate: Double

    init(sampleRate: Double = 1.0) {
        self.sampleRate = sampleRate
    }

    func shouldKeep(eventNamed _: String) -> Bool {
        sampleRate >= 1.0 || Double.random(in: 0...1) <= sampleRate
    }
}
