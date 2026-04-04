import CoreGraphics

struct ThemeDensity {
    let multiplier: CGFloat
    let variant: DensityVariant

    enum DensityVariant {
        case compact
        case comfortable
        case spacious
    }

    static let `default` = ThemeDensity(multiplier: 1.0, variant: .comfortable)
    static let compact = ThemeDensity(multiplier: 0.75, variant: .compact)
    static let spacious = ThemeDensity(multiplier: 1.25, variant: .spacious)
}
