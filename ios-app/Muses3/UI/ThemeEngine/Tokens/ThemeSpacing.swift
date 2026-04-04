import Combine
import CoreGraphics

struct ThemeSpacing {
    let screenPadding: CGFloat
    let sectionSpacing: CGFloat
    let contentSpacing: CGFloat
    let sidePanelWidth: CGFloat
    let sidePanelRowSpacing: CGFloat

    let xs: CGFloat
    let sm: CGFloat
    let md: CGFloat
    let lg: CGFloat
    let xl: CGFloat
    let section: CGFloat
    let cluster: CGFloat
    let inset: CGFloat
    let rail: CGFloat

    init(
        screenPadding: CGFloat,
        sectionSpacing: CGFloat,
        contentSpacing: CGFloat,
        sidePanelWidth: CGFloat,
        sidePanelRowSpacing: CGFloat,
        xs: CGFloat = 4,
        sm: CGFloat = 8,
        md: CGFloat = 12,
        lg: CGFloat = 16,
        xl: CGFloat = 24,
        section: CGFloat = 32,
        cluster: CGFloat = 12,
        inset: CGFloat = 16,
        rail: CGFloat = 20
    ) {
        self.screenPadding = screenPadding
        self.sectionSpacing = sectionSpacing
        self.contentSpacing = contentSpacing
        self.sidePanelWidth = sidePanelWidth
        self.sidePanelRowSpacing = sidePanelRowSpacing

        self.xs = xs
        self.sm = sm
        self.md = md
        self.lg = lg
        self.xl = xl
        self.section = section
        self.cluster = cluster
        self.inset = inset
        self.rail = rail
    }
}
