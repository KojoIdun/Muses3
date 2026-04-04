import Foundation

enum MotionTokens {
    /// Tap feedback and quick state nudges.
    static let quick: Double = 0.15

    /// General state transitions like tab/selection changes.
    static let regular: Double = 0.25

    /// Calm settling motion for progress or larger transitions.
    static let settling: Double = 0.5

    /// Subtle press feedback scale.
    static let pressScale: CGFloat = 0.97

    /// Selection and active-line transitions.
    static let activeTransition: Double = 0.2
}
