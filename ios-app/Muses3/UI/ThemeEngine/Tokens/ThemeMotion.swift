import CoreGraphics

struct ThemeMotion {
    let quick: Double
    let regular: Double
    let settling: Double
    let pressScale: CGFloat
    let activeTransition: Double

    static let `default` = ThemeMotion(
        quick: 0.15,
        regular: 0.25,
        settling: 0.5,
        pressScale: 0.97,
        activeTransition: 0.2
    )
}
