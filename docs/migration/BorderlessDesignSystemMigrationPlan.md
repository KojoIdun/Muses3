# Borderless Design System Migration Plan

> **Date**: April 4, 2026
> **Status**: Planning
> **Design Reference**: `ProfileView3.swift` (borderless profile mockup)
> **Specification**: `Borerless Design Guide.pdf`
> **Constraint**: Layout, functionality, and user experience remain unchanged. Only visual styling is refactored.

---

## Table of Contents

1. [Context & Current State](#1-context--current-state)
2. [Phase 0 — Rename NewUISystem to BorderlessUISystem](#2-phase-0--rename-newuisystem-to-borderlessuisystem)
3. [Phase 1 — Foundation: Tokens, Primitives & Theme](#3-phase-1--foundation-tokens-primitives--theme)
4. [Phase 2 — Borderless Components](#4-phase-2--borderless-components)
5. [Phase 3 — View-by-View Refactoring Plans](#5-phase-3--view-by-view-refactoring-plans)
6. [Phase 4 — Documentation Updates](#6-phase-4--documentation-updates)
7. [Phase 5 — Xcode Project File Update](#7-phase-5--xcode-project-file-update)
8. [Execution Order](#8-execution-order)
9. [Dark Mode & Light Mode Strategy](#9-dark-mode--light-mode-strategy)
10. [Verification Checklist](#10-verification-checklist)
11. [Empty/Placeholder Views (No Code Changes)](#11-emptyplaceholder-views-no-code-changes)

---

## 1. Context & Current State

### What is changing
The Muses iOS app currently uses a **glass morphism design system** — dark gradients, translucent panels, glowing borders, opacity-based surfaces, and heavy shadows. The **Borderless Design Guide** mandates migration to a **borderless aesthetic**: whitespace-driven layouts, typographic hierarchy, and semantic roles replace filled panels, strokes, and shadows.

### What is NOT changing
- **Layout structure** — VStacks, HStacks, ScrollViews, frame sizes, alignment
- **Functionality** — Business logic, navigation, state management, VIPER architecture
- **User experience** — Flows, interactions, gestures, form behavior

### Design Reference: ProfileView3.swift
`ProfileView3.swift` demonstrates the borderless philosophy in practice:
- Pure white background (`Color.white`) instead of gradient
- Typography-driven contrast system (`textPrimary`, `textSecondary`, `textMuted`)
- Spacing replaces visual containers (no panels, no borders)
- `ScoreGauge` — circular progress ring with abbreviated values
- Tab selection via text weight + thin underline (`ActiveLine`) instead of pills
- No `GlassPanel`, no `GlassSurface`, no `GlassPill`, no shadows

### Current Architecture (files that exist today)

#### UI/Components/ (7 glass components)
| File | Purpose |
|------|---------|
| `GlassButton.swift` | Primary/secondary action button with capsule fill |
| `GlassCard.swift` | Content card with glass surface + shadow |
| `GlassInputField.swift` | Text input with glass surface border |
| `GlassListContainer.swift` | Scrollable list with glass surface |
| `GlassPanel.swift` | Generic container with glass fill + stroke |
| `GlassStepIndicator.swift` | Multi-step progress indicator |
| `GlassTag.swift` | Selectable pill with fill/stroke states |

#### UI/DesignSystem/Tokens/ (9 token files)
| File | Content |
|------|---------|
| `ColorTokens.swift` | `backgroundGradient`, `surfaceFill/Stroke`, `interactiveFill/Stroke/SelectedFill`, `textPrimary/Selected` |
| `TypographyTokens.swift` | `heading` (20sb), `uiControl` (17sb), `smallLabel` (14sb), `microLabel` (12sb) |
| `SpacingTokens.swift` | `xSmall`(8), `small`(12), `medium`(16), `mediumLarge`(18), `large`(20), `xLarge`(22), `xxLarge`(24) |
| `RadiiTokens.swift` | Corner radii values |
| `ElevationTokens.swift` | Shadow color/radius values |
| `GlassColorTokens.swift` | Glass-specific color enum |
| `GlassTypographyTokens.swift` | Glass-specific font enum |
| `GlassSpacingTokens.swift` | Glass-specific spacing enum |
| `GlassElevationTokens.swift` | Glass-specific elevation enum |

#### UI/DesignSystem/Primitives/ (4 glass primitives)
`GlassBackground.swift`, `GlassSurface.swift`, `GlassPill.swift`, `GlassCapsule.swift`

#### UI/DesignSystem/Components/ (3 DS components)
`DSGlassButton.swift`, `DSGlassStepIndicator.swift`, `DSGlassTag.swift`

#### UI/ThemeEngine/ (8 files)
| File | Content |
|------|---------|
| `ThemeProtocol.swift` | Protocol with `id`, `displayName`, `colors`, `typography`, `spacing`, `elevation` |
| `ThemeManager.swift` | `@Published theme`, `setTheme()`, `availableThemes` array |
| `Environment+Theme.swift` | `@Environment(\.theme)` key, defaults to `DarkGlassTheme()` |
| `DarkGlassTheme.swift` | Primary theme + `#if DEBUG` variants: `LightGlassTheme`, `FrostedGlassTheme`, `BrandTheme` |
| `ThemeColors.swift` | Struct: `appBackgroundGradient`, `textPrimary`, `textOnAccent`, `error`, `glassSurface`, `glassStroke`, `tagSelectedFill`, `tagUnselectedFill`, `tagStroke`, `iconButtonFill`, `iconButtonStroke`, `primaryActionFill` |
| `ThemeTypography.swift` | Struct: `title`, `body`, `button`, `caption`, `category`, `selectedCategory` |
| `ThemeSpacing.swift` | Struct: `screenPadding`, `sectionSpacing`, `contentSpacing`, `sidePanelWidth`, `sidePanelRowSpacing` |
| `ThemeElevation.swift` | Struct: `sidePanelShadowColor/Radius/YOffset`, `selectedTagShadowColor/Radius`, `unselectedTagShadowColor/Radius` |

#### UI/Layout/ (8 files)
`ScreenContainer.swift`, `ModalScreenContainer.swift`, `PanelContainer.swift`, `VerticalSection.swift`, `HorizontalGroup.swift`, `CenteredStack.swift`, `ContentScroll.swift`, `KeyboardAwareScroll.swift`, `LayoutSpacer.swift`, `SafeAreaInsetContainer.swift`

#### UI/Roles/ (3 files)
| File | Content |
|------|---------|
| `ViewRole.swift` | Enum: `.primary`, `.secondary`, `.navigation`, `.destructive`, `.selection`, `.inline` |
| `RoleState.swift` | Struct: `isEnabled`, `isSelected` |
| `RoleStyleResolver.swift` | Maps `(theme, role, state)` -> `ResolvedRoleStyle` with `foregroundColor`, `backgroundColor`, `borderColor`, `shadowColor`, `opacity` |

#### NewUISystem/ (7 documentation files)
`DesignSystem.txt`, `ThemeEngine.txt`, `ViewRoleSystem.txt`, `ComponentLibrary.txt`, `LayoutLayer.txt`, `ScreenContainer.txt`, `StylingGuide.txt`

### Implemented Views (have actual rendering code)

| # | View | Path | Glass Components Used | Inline Styling |
|---|------|------|----------------------|----------------|
| 1 | LoginView | `Features/Authentication/Login/LoginView.swift` | GlassPanel, GlassButton | `.font(.largeTitle)`, `.bold()`, `.font(.footnote)`, `.foregroundStyle(.secondary)`, `.frame(height: 44)`, `.padding(12)`, `.overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(lineWidth: 1))` |
| 2 | SignupFlowView | `Features/Authentication/Signup/SignupFlowView.swift` | None (router) | None |
| 3 | SignupMethodView | `Features/Authentication/Signup/Views/SignupMethod/SignupMethodView.swift` | GlassTag, GlassButton | `.font(.title)`, `.foregroundStyle(.secondary)` |
| 4 | SignupIdentifierView | `Features/Authentication/Signup/Views/Identifier/SignupIdentifierView.swift` | GlassInputField, GlassPanel, GlassButton | `.overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(lineWidth: 1))` |
| 5 | SignupUsernameView | `Features/Authentication/Signup/Views/Username/SignupUsernameView.swift` | GlassButton | RoundedRectangle fills, color-reactive borders, validation indicators |
| 6 | SignupPasswordView | `Features/Authentication/Signup/Views/Password/SignupPasswordView.swift` | GlassPanel, GlassButton | `RoundedRectangle(cornerRadius: 12).fill(theme.colors.tagUnselectedFill)`, `.stroke(borderColor, lineWidth: 1)`, `Circle().fill(indicatorColor)` |
| 7 | SignupDisplayNameView | `Features/Authentication/Signup/Views/DisplayName/SignupDisplayNameView.swift` | GlassPanel, GlassButton | `RoundedRectangle(cornerRadius: 14)`, `.fill(Color(.secondarySystemBackground))`, `.stroke(Color(.separator))`, character counter |
| 8 | SignupBirthdayView | `Features/Authentication/Signup/Views/Birthday/SignupBirthdayView.swift` | GlassPanel, GlassButton | `.frame(height: 220)`, `.font(.title)`, `.fontWeight(.semibold)` |
| 9 | SignupLocationView | `Features/Authentication/Signup/Views/Location/SignupLocationView.swift` | GlassButton (x2) | Minimal — uses `theme.typography` and `theme.colors` already |
| 10 | SignupInterestsView | `Features/Authentication/Signup/Views/Interests/SignupInterestsView.swift` | GlassTag, GlassListContainer, GlassButton | Fixed widths for side panel |
| 11 | SignupRoleView | `Features/Authentication/Signup/Views/Role/SignupRoleView.swift` | GlassTag, GlassCard, GlassButton | TabView page style, `RoleInfoCardView` with GlassCard |
| 12 | SignupProfilePhotoView | `Features/Authentication/Signup/Views/ProfilePhoto/SignupProfilePhotoView.swift` | GlassCard, GlassButton (x3) | `Color.black.opacity(0.6)` overlay, `Circle()` clips, `.stroke(theme.colors.iconButtonStroke)` |
| 13 | SignupGuidelinesView | `Features/Authentication/Signup/Views/Guidelines/SignupGuidelinesView.swift` | GlassCard, GlassListContainer, GlassButton | Checkbox `.font(.system(size: 16, weight: .medium))`, `.font(.system(size: 12))` |
| 14 | SignupVerifyIdentifierView | `Features/Authentication/Signup/Views/VerifyIdentifier/SignupVerifyIdentifierView.swift` | GlassPanel, GlassButton (x2) | `.overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(lineWidth: 1))`, `.font(.title2)`, `.fontWeight(.semibold)` |
| 15 | EmailVerificationView | `Features/Authentication/EmailVerification/EmailVerificationView.swift` | None (standard SwiftUI) | `.textFieldStyle(.roundedBorder)`, `.buttonStyle(.borderedProminent)`, `.foregroundColor(.red/.green/.orange)` |
| 16 | PhoneVerificationView | `Features/Authentication/PhoneVerification/PhoneVerificationView.swift` | None (standard SwiftUI) | `.textFieldStyle(.roundedBorder)`, `.buttonStyle(.borderedProminent)`, `.foregroundColor(.red/.green/.secondary)` |
| 17 | VerificationMethodSelectionView | `Features/Authentication/VerificationMethodSelection/VerificationMethodSelectionView.swift` | None (standard SwiftUI) | `.font(.title)`, `.foregroundColor(.red)`, default Button styling |
| 18 | PrivacyPolicyPlaceholderView | `Features/Authentication/Signup/Views/Legal/PrivacyPolicyPlaceholderView.swift` | GlassCard | Minimal — uses theme tokens |
| 19 | TermsAndConditionsPlaceholderView | `Features/Authentication/Signup/Views/Legal/TermsAndConditionsPlaceholderView.swift` | GlassCard | Minimal — uses theme tokens |
| 20 | FeatureSurfacePlaceholderViews | `Application/AppRoot/FeatureSurfacePlaceholderViews.swift` | None | `.font(.title2)`, `.fontWeight(.semibold)`, `.font(.footnote)`, `.foregroundStyle(.secondary)` |

### Shared Components (have code)

| Component | Path |
|-----------|------|
| SignupHeader | `Features/Authentication/Signup/Components/SignupHeader.swift` |
| SignupSecureInputField | `Features/Authentication/Signup/Components/` (UIViewRepresentable) |
| VerificationCodeTextField | `Features/Authentication/Signup/Components/` (UIViewRepresentable) |
| SignupDateOfBirthPicker | `Features/Authentication/Signup/Components/` |
| MaskedPhoneTextField | `Features/Authentication/Signup/Components/` |
| FashionTagPillGlass | `Features/Authentication/Signup/Components/` |
| LoginUsernameInputField | `Features/Authentication/Login/` |
| LoginPasswordInputField | `Features/Authentication/Login/` |

---

## 2. Phase 0 — Rename NewUISystem to BorderlessUISystem

### Action
Rename the documentation folder and update all internal content references.

### Files to rename/move
```
NewUISystem/                    →  BorderlessUISystem/
  DesignSystem.txt              →  BorderlessUISystem/DesignSystem.txt
  ThemeEngine.txt               →  BorderlessUISystem/ThemeEngine.txt
  ViewRoleSystem.txt            →  BorderlessUISystem/ViewRoleSystem.txt
  ComponentLibrary.txt          →  BorderlessUISystem/ComponentLibrary.txt
  LayoutLayer.txt               →  BorderlessUISystem/LayoutLayer.txt
  ScreenContainer.txt           →  BorderlessUISystem/ScreenContainer.txt
  StylingGuide.txt              →  BorderlessUISystem/StylingGuide.txt
```

### Content changes
All 7 files will be **completely rewritten** in Phase 4 to document the borderless system. The rename happens first so that subsequent phases can reference the correct folder.

### Steps
1. `git mv NewUISystem/ BorderlessUISystem/`
2. Update any references to `NewUISystem/` in project documentation, `CLAUDE.md`, or other docs

---

## 3. Phase 1 — Foundation: Tokens, Primitives & Theme

### 1A. Token Updates

#### Modify: `ios-app/Muses3/UI/DesignSystem/Tokens/ColorTokens.swift`

**Current state**: Glass-specific colors (`backgroundGradient`, `surfaceFill`, `surfaceStroke`, `interactiveFill`, `interactiveStroke`, `interactiveSelectedFill`, `textPrimary` white, `textSelected` black)

**Add borderless semantic colors**:
```swift
// Borderless semantic colors
static let borderlessBackground = Color.white                    // Light mode canvas
static let borderlessSurface = Color(white: 0.97)               // Subtle surface differentiation
static let borderlessTextPrimary = Color.black                   // Strong contrast text
static let borderlessTextSecondary = Color.black.opacity(0.6)    // Medium contrast text
static let borderlessTextMuted = Color.black.opacity(0.4)        // Low contrast metadata
static let borderlessAccent = Color.black                        // Emphasis/active indicators
static let borderlessDividerSubtle = Color.black.opacity(0.08)   // Faint separation line
static let borderlessDestructive = Color.red                     // Error/danger state
static let borderlessSuccess = Color.green                       // Success confirmation
static let borderlessWarning = Color.orange                      // Warning state
static let borderlessOverlay = Color.black.opacity(0.6)          // Modal overlay
static let borderlessInputFill = Color.black.opacity(0.04)       // Subtle input background
static let borderlessActiveLine = Color.black                    // Active/selected underline
static let borderlessTrack = Color.black.opacity(0.08)           // Gauge/progress track
```

**Keep existing glass colors** — they remain for backward compatibility during migration.

#### Modify: `ios-app/Muses3/UI/DesignSystem/Tokens/TypographyTokens.swift`

**Current state**: `heading` (20sb), `uiControl` (17sb), `smallLabel` (14sb), `microLabel` (12sb) — all semibold

**Add borderless typography scale** (from PDF spec):
```swift
// Borderless typography scale
static let display   = Font.system(size: 34, weight: .bold)       // 32-40pt, hero titles
static let title     = Font.system(size: 26, weight: .semibold)   // 24-28pt, section headers
static let subtitle  = Font.system(size: 19, weight: .medium)     // 18-20pt, subheads
static let body      = Font.system(size: 16, weight: .regular)    // 15-17pt, body text
static let label     = Font.system(size: 14, weight: .medium)     // 13-15pt, button labels, tags
static let micro     = Font.system(size: 12, weight: .regular)    // 11-12pt, hints, timestamps
static let metric    = Font.system(size: 15, weight: .semibold)   // 14-16pt, gauge values
static let action    = Font.system(size: 16, weight: .medium)     // Matches body/label for buttons
```

#### Modify: `ios-app/Muses3/UI/DesignSystem/Tokens/SpacingTokens.swift`

**Current state**: `xSmall`(8) through `xxLarge`(24)

**Add borderless modular scale**:
```swift
// Borderless spacing scale
static let bXs: CGFloat = 4          // Extra small
static let bSm: CGFloat = 8          // Small
static let bMd: CGFloat = 12         // Medium
static let bLg: CGFloat = 16         // Large
static let bXl: CGFloat = 24         // Extra large
static let bSection: CGFloat = 32    // Between vertical sections
static let bCluster: CGFloat = 12    // Within section grouping
static let bInset: CGFloat = 16      // Internal padding
static let bRail: CGFloat = 20       // Horizontal content margins (matches ProfileView3)
```

#### Modify: `ios-app/Muses3/UI/DesignSystem/Tokens/RadiiTokens.swift`

**Changes**: Add minimal borderless radii. Borderless uses fewer radii since most containers are removed.
```swift
static let borderlessInput: CGFloat = 8     // Subtle input field rounding
static let borderlessCard: CGFloat = 12     // Minimal card rounding
static let borderlessNone: CGFloat = 0      // No rounding for dividers/lines
```

#### Modify: `ios-app/Muses3/UI/DesignSystem/Tokens/ElevationTokens.swift`

**Changes**: Add borderless elevation (minimal/none):
```swift
static let borderlessNone: Color = Color.clear
static let borderlessSubtle: Color = Color.black.opacity(0.04)  // Very faint, rarely used
```

#### Create: `ios-app/Muses3/UI/DesignSystem/Tokens/MotionTokens.swift`

New file with borderless motion values:
```swift
enum MotionTokens {
    static let quick: Double = 0.15          // Tap feedback
    static let regular: Double = 0.25        // Tab switching, line movements
    static let settling: Double = 0.5        // Progress indicators, calm easing
    static let pressScale: CGFloat = 0.97    // Slight scale on press (no overshoot)
    static let activeTransition: Double = 0.2 // Smooth toggling of selection states
}
```

#### Create: `ios-app/Muses3/UI/DesignSystem/Tokens/DensityTokens.swift`

New file with density variants:
```swift
enum DensityTokens {
    static let compact: CGFloat = 0.75      // Tight spacing multiplier for feeds
    static let comfortable: CGFloat = 1.0   // Default balanced spacing
    static let spacious: CGFloat = 1.25     // Generous spacing for profiles
}
```

#### Glass token files — NO CHANGES
`GlassColorTokens.swift`, `GlassTypographyTokens.swift`, `GlassSpacingTokens.swift`, `GlassElevationTokens.swift` remain untouched. They will be deprecated after full migration.

---

### 1B. New Primitives

Create new files in `ios-app/Muses3/UI/DesignSystem/Primitives/`:

#### Create: `BorderlessCanvas.swift`
Pure background fill replacing `GlassBackground`. Reads background color from theme.
```
- Fills entire screen with theme background color (white in light, dark in dark mode)
- .ignoresSafeArea() for full-bleed
- Reference: ProfileView3.Theme.bg = Color.white
```

#### Create: `ContentRail.swift`
Horizontal padding primitive that creates consistent lateral margins.
```
- Applies horizontal padding of theme.spacing.rail (20pt per ProfileView3)
- Optional max width constraint
- Reference: ProfileView3 uses .padding(.horizontal, 20)
```

#### Create: `ActiveLine.swift`
Thin underline for selected/active state indicators.
```
- Rectangle with height of 1pt (per ProfileView3 tab indicator)
- Color from theme (textPrimary when selected, clear when not)
- Reference: ProfileView3.TabsView uses Rectangle().fill(...).frame(height: 1)
```

#### Create: `MetricRing.swift`
Circular gauge with animated progress and abbreviated values.
```
- Background track: Circle().stroke(theme track color, lineWidth: 6)
- Progress ring: Circle().trim(from: 0, to: progress).stroke(accent, lineWidth: 6, lineCap: .round)
- .rotationEffect(.degrees(-90)) for top start
- .animation(.easeOut(duration: MotionTokens.settling))
- Center text with abbreviated value (Int.abbreviated() extension)
- Reference: ProfileView3.ScoreGauge implementation
```

#### Create: `QuietDivider.swift`
Subtle divider used only when spacing alone isn't enough.
```
- Rectangle with height of 0.5pt
- Color: theme dividerSubtle (black.opacity(0.08))
- Used sparingly — spacing is preferred over visible dividers
```

#### Existing glass primitives — NO CHANGES
`GlassBackground.swift`, `GlassSurface.swift`, `GlassPill.swift`, `GlassCapsule.swift` remain untouched for backward compatibility.

---

### 1C. Theme Engine Updates

#### Modify: `ios-app/Muses3/UI/ThemeEngine/ThemeProtocol.swift`

**Current state**:
```swift
protocol ThemeProtocol {
    var id: String { get }
    var displayName: String { get }
    var colors: ThemeColors { get }
    var typography: ThemeTypography { get }
    var spacing: ThemeSpacing { get }
    var elevation: ThemeElevation { get }
}
```

**Add new properties**:
```swift
var motion: ThemeMotion { get }
var density: ThemeDensity { get }
```

Provide default implementations via protocol extension so existing glass themes don't break:
```swift
extension ThemeProtocol {
    var motion: ThemeMotion { ThemeMotion.default }
    var density: ThemeDensity { ThemeDensity.default }
}
```

#### Modify: `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeColors.swift`

**Current state**: 13 properties (all glass-specific: `appBackgroundGradient`, `glassSurface`, `glassStroke`, `tagSelectedFill`, etc.)

**Add borderless semantic color properties**:
```swift
// Borderless semantic colors
let background: Color
let surface: Color
let textSecondary: Color
let textMuted: Color
let accent: Color
let dividerSubtle: Color
let destructive: Color
let success: Color
let warning: Color
let overlay: Color
let inputFill: Color
let activeLine: Color
let track: Color
```

Provide defaults via init extension so existing glass themes compile without changes:
```swift
init(/* existing params */) {
    // existing assignments...
    // borderless defaults (glass themes get sensible fallbacks)
    self.background = .black
    self.surface = Color(white: 0.1)
    self.textSecondary = .white.opacity(0.6)
    self.textMuted = .white.opacity(0.4)
    self.accent = .white
    self.dividerSubtle = .white.opacity(0.08)
    self.destructive = error
    self.success = .green
    self.warning = .orange
    self.overlay = .black.opacity(0.6)
    self.inputFill = .white.opacity(0.04)
    self.activeLine = .white
    self.track = .white.opacity(0.08)
}
```

Add a second initializer for borderless themes that sets all properties explicitly.

#### Modify: `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeTypography.swift`

**Current state**: 6 properties (`title`, `body`, `button`, `caption`, `category`, `selectedCategory`)

**Add borderless typography properties**:
```swift
let display: Font      // 32-40pt bold — hero titles
let subtitle: Font     // 18-20pt medium — subheads
let label: Font        // 13-15pt medium — tags, small headings
let micro: Font        // 11-12pt regular — hints, timestamps
let metric: Font       // 14-16pt semibold — gauge values
let action: Font       // matches body/label — interactive text
```

Provide defaults in existing init so glass themes don't break.

#### Modify: `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeSpacing.swift`

**Current state**: 5 properties (`screenPadding`, `sectionSpacing`, `contentSpacing`, `sidePanelWidth`, `sidePanelRowSpacing`)

**Add borderless spacing properties**:
```swift
let xs: CGFloat        // 4
let sm: CGFloat        // 8
let md: CGFloat        // 12
let lg: CGFloat        // 16
let xl: CGFloat        // 24
let section: CGFloat   // 32 — between vertical sections
let cluster: CGFloat   // 12 — within section grouping
let inset: CGFloat     // 16 — internal padding
let rail: CGFloat      // 20 — horizontal content margins
```

#### Modify: `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeElevation.swift`

**Current state**: 7 shadow-related properties

**Add borderless elevation** (minimal):
```swift
let borderlessNone: Color       // .clear
let borderlessSubtle: Color     // Very faint shadow for rare use
```

#### Create: `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeMotion.swift`

```swift
struct ThemeMotion {
    let quick: Double           // 0.15 — tap feedback
    let regular: Double         // 0.25 — tab switching
    let settling: Double        // 0.5  — progress indicators
    let pressScale: CGFloat     // 0.97 — press scale
    let activeTransition: Double // 0.2  — selection toggle

    static let `default` = ThemeMotion(
        quick: 0.15, regular: 0.25, settling: 0.5,
        pressScale: 0.97, activeTransition: 0.2
    )
}
```

#### Create: `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeDensity.swift`

```swift
struct ThemeDensity {
    let multiplier: CGFloat     // Applied to spacing tokens
    let variant: DensityVariant

    enum DensityVariant { case compact, comfortable, spacious }

    static let `default` = ThemeDensity(multiplier: 1.0, variant: .comfortable)
    static let compact = ThemeDensity(multiplier: 0.75, variant: .compact)
    static let spacious = ThemeDensity(multiplier: 1.25, variant: .spacious)
}
```

#### Create: `ios-app/Muses3/UI/ThemeEngine/Themes/BorderlessLightTheme.swift`

Primary borderless theme — **light mode**:
```swift
struct BorderlessLightTheme: ThemeProtocol {
    let id = "borderless-light"
    let displayName = "Borderless Light"

    let colors = ThemeColors(/* borderless light values */)
    // background: .white
    // surface: Color(white: 0.97)
    // textPrimary: .black
    // textSecondary: Color.black.opacity(0.6)
    // textMuted: Color.black.opacity(0.4)
    // accent: .black
    // dividerSubtle: Color.black.opacity(0.08)
    // destructive: .red
    // overlay: Color.black.opacity(0.6)
    // inputFill: Color.black.opacity(0.04)
    // activeLine: .black
    // track: Color.black.opacity(0.08)

    let typography = ThemeTypography(/* borderless scale */)
    let spacing = ThemeSpacing(/* borderless spacing with rail: 20 */)
    let elevation = ThemeElevation(/* minimal/none */)
    let motion = ThemeMotion.default
    let density = ThemeDensity.default
}
```

#### Create: `ios-app/Muses3/UI/ThemeEngine/Themes/BorderlessDarkTheme.swift`

Borderless theme — **dark mode**:
```swift
struct BorderlessDarkTheme: ThemeProtocol {
    let id = "borderless-dark"
    let displayName = "Borderless Dark"

    let colors = ThemeColors(/* borderless dark values */)
    // background: Color(white: 0.08)
    // surface: Color(white: 0.12)
    // textPrimary: .white
    // textSecondary: Color.white.opacity(0.6)
    // textMuted: Color.white.opacity(0.4)
    // accent: .white
    // dividerSubtle: Color.white.opacity(0.08)
    // destructive: Color(red: 1.0, green: 0.36, blue: 0.36)
    // overlay: Color.black.opacity(0.7)
    // inputFill: Color.white.opacity(0.06)
    // activeLine: .white
    // track: Color.white.opacity(0.1)

    let typography = ThemeTypography(/* same borderless scale */)
    let spacing = ThemeSpacing(/* same borderless spacing */)
    let elevation = ThemeElevation(/* minimal/none */)
    let motion = ThemeMotion.default
    let density = ThemeDensity.default
}
```

#### Modify: `ios-app/Muses3/UI/ThemeEngine/ThemeManager.swift`

**Changes**:
- Change default theme from `DarkGlassTheme()` to `BorderlessLightTheme()`
- Add `BorderlessLightTheme` and `BorderlessDarkTheme` to `availableThemes`
- Add method to respond to system appearance changes (dark/light mode toggle)
- Add `@AppStorage("preferredAppearance")` for user preference persistence

#### Modify: `ios-app/Muses3/UI/ThemeEngine/Environment+Theme.swift`

**Change**: Update default value from `DarkGlassTheme()` to `BorderlessLightTheme()`:
```swift
private struct ThemeEnvironmentKey: EnvironmentKey {
    static let defaultValue: any ThemeProtocol = BorderlessLightTheme()
}
```

---

### 1D. Role System Updates

#### Modify: `ios-app/Muses3/UI/Roles/ViewRole.swift`

**Current state**: Enum with 6 cases: `.primary`, `.secondary`, `.navigation`, `.destructive`, `.selection`, `.inline`

**Changes**: The `.inline` role already exists. No enum changes needed.

#### Modify: `ios-app/Muses3/UI/Roles/RoleStyleResolver.swift`

**Current state**: Returns `ResolvedRoleStyle` with `foregroundColor`, `backgroundColor`, `borderColor`, `shadowColor`, `opacity` — all glass-oriented (fills, strokes, shadows).

**Changes**: Create `BorderlessRoleStyleResolver` (or add borderless path to existing resolver) that maps roles to borderless expressions:

| Role | Normal State | Selected/Pressed | Disabled |
|------|-------------|-----------------|----------|
| `.primary` | `textPrimary`, semibold weight, generous hit area, subtle tint on press | Increased emphasis, apply `pressScale` motion | `opacity: 0.4` |
| `.secondary` | `textSecondary`, medium weight, transparent background | Underline or active line on press | `opacity: 0.4` |
| `.navigation` | Compact, aligned to content rail, icon-driven | Clear affordances | `opacity: 0.4` |
| `.selection` | Normal weight, `activeLine` when selected, accent color | Animate underline fill, increase weight | `opacity: 0.4` |
| `.destructive` | `destructive` color, subtle contrast, never filled | Increase emphasis | `opacity: 0.4` |
| `.inline` | Inline text, transparent background | Underline or accent tint | `opacity: 0.4` |

**Key difference from glass**: Borderless roles use **weight, opacity, underlines, and tint** — never filled capsules, strokes, or shadows.

#### `ios-app/Muses3/UI/Roles/RoleState.swift` — NO CHANGES

The `isEnabled`/`isSelected` state struct is universal.

---

## 4. Phase 2 — Borderless Components

### New files to create in `ios-app/Muses3/UI/Components/Borderless/`

| New Component | File | Replaces | Key Changes |
|--------------|------|----------|-------------|
| ContentSection | `ContentSection.swift` | GlassPanel | Vertical spacing + optional title row. No filled panel, no stroke, no shadow. Content grouped by whitespace only. |
| SelectionText | `SelectionText.swift` | GlassTag | Text-only. Active state = increased weight + underline/tint. No pill shape, no fill, no stroke. Reference: ProfileView3 tabs. |
| PrimaryTextAction | `PrimaryTextAction.swift` | GlassButton (primary) | High-contrast text, large hit area, `.primary` role. `pressScale` animation on tap. No capsule fill. |
| SecondaryTextAction | `SecondaryTextAction.swift` | GlassButton (secondary) | Lower contrast/weight, `.secondary` role. Transparent background. |
| BorderlessStepIndicator | `BorderlessStepIndicator.swift` | GlassStepIndicator | "Step X of Y" text + thin horizontal progress bar. No dots/circles. |
| BorderlessInputField | `BorderlessInputField.swift` | GlassInputField | Label-first design. Subtle baseline or low-opacity fill (`inputFill`). No visible border/stroke. |
| BorderlessMetric | `BorderlessMetric.swift` | (new) | MetricRing + label. Displays score/followers with abbreviated values. Reference: ProfileView3.ScoreGauge. |
| BorderlessListRow | `BorderlessListRow.swift` | GlassListContainer | Vertical rhythm with optional QuietDivider separators. No glass surface wrapper. |
| BorderlessProfileHeader | `BorderlessProfileHeader.swift` | (future profiles) | IdentityStack + MetricRing + metadata cluster. Reference: ProfileView3.HeaderView. |
| BorderlessCard | `BorderlessCard.swift` | GlassCard | Minimal container using spacing. No heavy shadow, no glass fill. Optional very subtle background (`surface` color). |

### Component-to-Glass Mapping Table

```
GlassPanel           →  ContentSection
GlassTag             →  SelectionText
GlassButton(.primary) →  PrimaryTextAction
GlassButton(.secondary) → SecondaryTextAction
GlassButton(.inline)  →  SecondaryTextAction with .inline role
GlassStepIndicator   →  BorderlessStepIndicator
GlassInputField      →  BorderlessInputField
GlassCard            →  BorderlessCard
GlassListContainer   →  BorderlessListRow
GlassBackground      →  BorderlessCanvas
GlassSurface         →  (removed — use spacing)
GlassPill            →  (removed — use SelectionText)
GlassCapsule         →  (removed — use text actions)
```

### Existing glass components — NO CHANGES
All `Glass*.swift` files remain untouched for backward compatibility during migration.

### Layout Updates

#### Modify: `ios-app/Muses3/UI/Layout/Containers/ScreenContainer.swift`

**Current state**:
```swift
var body: some View {
    ZStack {
        GlassBackground()
        VStack(spacing: theme.spacing.sectionSpacing) {
            content
        }
        .padding(theme.spacing.screenPadding)
    }
}
```

**Change**: Use `BorderlessCanvas` instead of `GlassBackground` when a borderless theme is active:
```swift
var body: some View {
    ZStack {
        if theme is BorderlessLightTheme || theme is BorderlessDarkTheme {
            BorderlessCanvas()
        } else {
            GlassBackground()
        }
        VStack(spacing: theme.spacing.sectionSpacing) {
            content
        }
        .padding(theme.spacing.screenPadding)
    }
}
```

Alternatively, use a protocol flag `var isBorderless: Bool` on `ThemeProtocol` for cleaner switching.

#### Create: `ios-app/Muses3/UI/Layout/Containers/SafeAreaActionBar.swift`

Fixed bottom bar for primary actions:
```
- Positioned at bottom safe area
- Applies ContentRail horizontal padding
- Contains primary action button(s)
- Subtle top QuietDivider for separation
```

---

## 5. Phase 3 — View-by-View Refactoring Plans

> **Constraint for ALL views**: No changes to layout structure, functionality, or user experience. Only swap glass components to borderless components and replace inline styling with token references.

---

### 3.1 LoginView.swift

**Path**: `ios-app/Muses3/Features/Authentication/Login/LoginView.swift`

#### Current Glass Usage
- `GlassPanel { ... }` — wraps the username + password fields
- `GlassButton(title:role:isLoading:isEnabled:)` — Login action (`.primary` role)

#### Current Inline Styling
- `.font(.largeTitle).bold()` — title
- `.font(.footnote)` — subtitle, error text, links
- `.foregroundStyle(.secondary)` — subtitle text
- `.foregroundStyle(.red)` — error messages
- `.frame(height: 44)` — hardcoded field height
- `.padding(12)` — field padding
- `.overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(lineWidth: 1))` — field borders (x2)
- `.font(.footnote.weight(.semibold))` — Sign Up link

#### Refactoring Steps

| # | Current Code | Replacement | Notes |
|---|-------------|-------------|-------|
| 1 | `GlassPanel { ... }` | `ContentSection { ... }` | Remove filled panel. Content grouped by spacing only. |
| 2 | `GlassButton(title: "Login", role: .primary, ...)` | `PrimaryTextAction(title: "Login", isLoading: ..., isEnabled: ...) { ... }` | High-contrast text button with `.primary` role. |
| 3 | `.font(.largeTitle).bold()` | `.font(theme.typography.display)` | Use borderless display token (34pt bold). |
| 4 | `.font(.footnote)` (subtitle) | `.font(theme.typography.micro)` | Use borderless micro token (12pt regular). |
| 5 | `.font(.footnote)` (errors) | `.font(theme.typography.micro)` | Consistent micro for helper/error text. |
| 6 | `.foregroundStyle(.secondary)` | `.foregroundColor(theme.colors.textSecondary)` | Use theme semantic color. |
| 7 | `.foregroundStyle(.red)` | `.foregroundColor(theme.colors.destructive)` | Use theme destructive color. |
| 8 | `.frame(height: 44).padding(12)` | Use `BorderlessInputField` wrapper | Input field manages its own sizing via density tokens. |
| 9 | `.overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(lineWidth: 1))` (x2) | Remove entirely | BorderlessInputField uses subtle baseline, no visible border. |
| 10 | `Button("Sign Up") { ... }.font(.footnote.weight(.semibold))` | `SecondaryTextAction(title: "Sign Up") { ... }` | `.inline` role for text-only action. |
| 11 | `Button("Forgot password?").foregroundStyle(.secondary).underline()` | `SecondaryTextAction(title: "Forgot password?") { ... }` | `.inline` role with underline. |

#### Sub-Components to Update

**LoginUsernameInputField.swift**:
- Remove any glass border/overlay styling
- Use borderless input styling: subtle baseline or `inputFill` background
- Keep UIViewRepresentable internals unchanged (functional)

**LoginPasswordInputField.swift**:
- Same changes as LoginUsernameInputField

#### Dark Mode Considerations
- `theme.colors.background` provides white (light) or dark gray (dark)
- `theme.colors.textPrimary` inverts automatically
- `theme.colors.inputFill` uses appropriate opacity per mode
- Error colors use `theme.colors.destructive` which is defined per theme

---

### 3.2 SignupFlowView.swift

**Path**: `ios-app/Muses3/Features/Authentication/Signup/SignupFlowView.swift`

#### Current Glass Usage
None — this is a pure router/container view.

#### Refactoring Steps
**No code changes needed.** This view contains only:
- `@EnvironmentObject` declarations
- A `switch flow.step` that renders child views
- `SignupHeader()` call
- Lifecycle modifiers (`.onAppear`, `.onChange`)

The only indirect change: when `ScreenContainer` switches to `BorderlessCanvas`, this view's children will automatically inherit the borderless background.

---

### 3.3 SignupMethodView.swift

**Path**: `ios-app/Muses3/Features/Authentication/Signup/Views/SignupMethod/SignupMethodView.swift`

#### Current Glass Usage
- `GlassTag(title:role:isSelected:isEnabled:)` — email/phone method selection
- `GlassButton(title:role:isLoading:isEnabled:)` — Continue button

#### Current Inline Styling
- `.font(.title)` / `.font(theme.typography.title)` — screen title
- `.foregroundStyle(.secondary)` — helper text

#### Refactoring Steps

| # | Current Code | Replacement | Notes |
|---|-------------|-------------|-------|
| 1 | `GlassTag(title: "Email", role: .selection, isSelected: ...)` | `SelectionText(title: "Email", isSelected: ...) { ... }` | Text-only. Active = weight + underline/tint. No pill. |
| 2 | `GlassTag(title: "Phone", role: .selection, isSelected: ...)` | `SelectionText(title: "Phone", isSelected: ...) { ... }` | Same as above. |
| 3 | `GlassButton(title: "Continue", role: .primary, ...)` | `PrimaryTextAction(title: "Continue", ...) { ... }` | High-contrast text action. |
| 4 | `.font(.title)` or `theme.typography.title` | `.font(theme.typography.title)` | Already using theme — verify it maps to borderless title (26pt semibold). |
| 5 | `.foregroundStyle(.secondary)` | `.foregroundColor(theme.colors.textSecondary)` | Use theme semantic color. |

#### Dark Mode Considerations
- `SelectionText` active state uses `theme.colors.accent` (black in light, white in dark)
- `ActiveLine` color follows `theme.colors.activeLine`

---

### 3.4 SignupIdentifierView.swift

**Path**: `ios-app/Muses3/Features/Authentication/Signup/Views/Identifier/SignupIdentifierView.swift`

#### Current Glass Usage
- `GlassInputField` — email/phone input
- `GlassPanel { ... }` — wraps input fields
- `GlassButton` — Continue button

#### Current Inline Styling
- `.overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(lineWidth: 1))` — field border

#### Refactoring Steps

| # | Current Code | Replacement | Notes |
|---|-------------|-------------|-------|
| 1 | `GlassInputField(...)` | `BorderlessInputField(...)` | Label-first, subtle baseline, no visible border. |
| 2 | `GlassPanel { ... }` | `ContentSection { ... }` | Remove filled panel. |
| 3 | `GlassButton(...)` | `PrimaryTextAction(...)` | Primary action. |
| 4 | `.overlay(RoundedRectangle(...).strokeBorder(...))` | Remove entirely | BorderlessInputField has no border. |
| 5 | Inline `.font` / `.foregroundStyle` | Theme token references | `theme.typography.*`, `theme.colors.*` |

**MaskedPhoneTextField** — keep internal UIViewRepresentable logic. Only update container styling (remove border overlay).

#### Dark Mode Considerations
- `BorderlessInputField` uses `theme.colors.inputFill` which adjusts per theme
- Error text uses `theme.colors.destructive`

---

### 3.5 SignupUsernameView.swift

**Path**: `ios-app/Muses3/Features/Authentication/Signup/Views/Username/SignupUsernameView.swift`

#### Current Glass Usage
- `GlassButton` — Continue button

#### Current Inline Styling
- RoundedRectangle fills with `theme.colors.tagUnselectedFill`
- Color-reactive borders (green/red/orange based on validation status)
- Validation indicator icons (checkmark, X, spinner)
- Custom inline field with `.background(RoundedRectangle(...))` and `.overlay(RoundedRectangle(...).stroke(...))`

#### Refactoring Steps

| # | Current Code | Replacement | Notes |
|---|-------------|-------------|-------|
| 1 | `GlassButton(...)` | `PrimaryTextAction(...)` | Primary action. |
| 2 | `.background(RoundedRectangle(cornerRadius: 12).fill(theme.colors.tagUnselectedFill))` | `.background(RoundedRectangle(cornerRadius: 8).fill(theme.colors.inputFill))` | Low-opacity fill per borderless spec. |
| 3 | `.overlay(RoundedRectangle(cornerRadius: 12).stroke(borderColor, lineWidth: 1))` | Remove full border; add subtle bottom baseline only | Change from full rectangle border to bottom-only underline that changes color on validation. |
| 4 | Color-reactive borders (green/red/orange) | Color-reactive baseline only | Keep the same color logic but apply it to a thin bottom line, not a full border. |
| 5 | Validation indicator icons (checkmark, X, spinner) | **Keep unchanged** | These are functional UX elements, not glass styling. |
| 6 | Inline `.font` values | Theme typography tokens | `theme.typography.body` for input, `theme.typography.micro` for status text. |

#### Dark Mode Considerations
- Validation colors (green/red) work in both modes
- `theme.colors.inputFill` provides appropriate subtle background per mode
- Baseline color uses `theme.colors.activeLine` (inverts per mode)

---

### 3.6 SignupPasswordView.swift

**Path**: `ios-app/Muses3/Features/Authentication/Signup/Views/Password/SignupPasswordView.swift`

#### Current Glass Usage
- `GlassPanel { ... }` — wraps password fields
- `GlassButton(title: "Continue", role: .primary, ...)` — submit action

#### Current Inline Styling
- `RoundedRectangle(cornerRadius: 12).fill(theme.colors.tagUnselectedFill)` — field background
- `.overlay(RoundedRectangle(cornerRadius: 12).stroke(borderColor, lineWidth: 1))` — color-reactive border
- `Circle().fill(indicatorColor).frame(width: 12, height: 12)` — validation indicator dots
- `.font(.subheadline)`, `.font(.footnote)` — text sizing

#### Refactoring Steps

| # | Current Code | Replacement | Notes |
|---|-------------|-------------|-------|
| 1 | `GlassPanel { ... }` | `ContentSection { ... }` | Remove filled panel, use spacing. |
| 2 | `GlassButton(title: "Continue", role: .primary, ...)` | `PrimaryTextAction(title: "Continue", ...) { ... }` | Text action. |
| 3 | `.fill(theme.colors.tagUnselectedFill)` | `.fill(theme.colors.inputFill)` | Low-opacity borderless input fill. |
| 4 | `.overlay(RoundedRectangle(...).stroke(borderColor, lineWidth: 1))` | Subtle bottom baseline with `borderColor` | Replace full border with bottom-only indicator line. |
| 5 | `Circle().fill(indicatorColor).frame(width: 12, height: 12)` | **Keep unchanged** | Functional UX — password requirement indicator. |
| 6 | `.font(.subheadline)` | `.font(theme.typography.body)` | Borderless body token. |
| 7 | `.font(.footnote)` | `.font(theme.typography.micro)` | Borderless micro token. |
| 8 | `.foregroundStyle(.secondary)` | `.foregroundColor(theme.colors.textSecondary)` | Theme color. |

**SignupSecureInputField** — UIViewRepresentable. Keep internal logic. Only update container styling (remove glass border, use borderless input fill + baseline).

#### Dark Mode Considerations
- Password indicator circles (green/red/gray) work in both modes
- `theme.colors.inputFill` adjusts per mode
- Error text uses `theme.colors.destructive`

---

### 3.7 SignupDisplayNameView.swift

**Path**: `ios-app/Muses3/Features/Authentication/Signup/Views/DisplayName/SignupDisplayNameView.swift`

#### Current Glass Usage
- `GlassPanel { ... }` — wraps input field
- `GlassButton(title: "Continue", role: .primary, ...)` — submit action

#### Current Inline Styling
- `RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(.secondarySystemBackground))` — field background
- `.overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color(.separator), lineWidth: 1))` — field border
- `.clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))`
- Character counter text `"\(count)/\(max)"` with `.font(.footnote).foregroundStyle(.secondary)`

#### Refactoring Steps

| # | Current Code | Replacement | Notes |
|---|-------------|-------------|-------|
| 1 | `GlassPanel { ... }` | `ContentSection { ... }` | Remove filled panel. |
| 2 | `GlassButton(...)` | `PrimaryTextAction(...)` | Text action. |
| 3 | `.fill(Color(.secondarySystemBackground))` | `.fill(theme.colors.inputFill)` | Borderless input fill. |
| 4 | `.stroke(Color(.separator), lineWidth: 1)` | Remove — add subtle baseline instead | No full border in borderless. |
| 5 | `.clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))` | `.clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))` | Smaller borderless radius. |
| 6 | Character counter `.font(.footnote).foregroundStyle(.secondary)` | `.font(theme.typography.micro).foregroundColor(theme.colors.textMuted)` | Muted for counter — less emphasis than secondary. |
| 7 | `.font(.subheadline).foregroundStyle(.secondary)` (helper text) | `.font(theme.typography.body).foregroundColor(theme.colors.textSecondary)` | Theme tokens. |

**SignupDisplayNameInputField** — UIViewRepresentable. Keep internal `UITextField` logic. Only update container styling.

#### Dark Mode Considerations
- `theme.colors.inputFill` adjusts per mode (replaces `Color(.secondarySystemBackground)` which already adapts but via UIKit)
- Character counter uses `theme.colors.textMuted` which inverts

---

### 3.8 SignupBirthdayView.swift

**Path**: `ios-app/Muses3/Features/Authentication/Signup/Views/Birthday/SignupBirthdayView.swift`

#### Current Glass Usage
- `GlassPanel { ... }` — wraps date picker
- `GlassButton(title: "Continue", role: .primary)` — action

#### Current Inline Styling
- `.font(.title).fontWeight(.semibold)` — title
- `.frame(height: 220)` — picker height (layout constraint)
- `.foregroundColor(.red)` — error message

#### Refactoring Steps

| # | Current Code | Replacement | Notes |
|---|-------------|-------------|-------|
| 1 | `GlassPanel { ... }` | `ContentSection { ... }` | Remove filled panel, use spacing around picker. |
| 2 | `GlassButton(title: "Continue", role: .primary)` | `PrimaryTextAction(title: "Continue") { ... }` | Text action. |
| 3 | `.font(.title).fontWeight(.semibold)` | `.font(theme.typography.title)` | Borderless title token (26pt semibold). |
| 4 | `.frame(height: 220)` | **Keep unchanged** | Layout constraint for picker — not visual styling. |
| 5 | `.foregroundColor(.red)` | `.foregroundColor(theme.colors.destructive)` | Theme color. |
| 6 | `.font(.footnote)` | `.font(theme.typography.micro)` | Error text sizing. |

**SignupDateOfBirthPicker** — keep completely unchanged (functional component).

#### Dark Mode Considerations
- Native `DatePicker` adapts to color scheme automatically
- `ContentSection` has no background to conflict
- Text colors from theme invert correctly

---

### 3.9 SignupLocationView.swift

**Path**: `ios-app/Muses3/Features/Authentication/Signup/Views/Location/SignupLocationView.swift`

#### Current Glass Usage
- `GlassButton(title: "Allow location", role: .primary, ...)` — primary action
- `GlassButton(title: "Not now", role: .secondary, ...)` — skip action

#### Current Inline Styling
Minimal — already uses `theme.typography.title`, `theme.colors.error`, `.font(.subheadline)`, `.foregroundStyle(.secondary)`

#### Refactoring Steps

| # | Current Code | Replacement | Notes |
|---|-------------|-------------|-------|
| 1 | `GlassButton(title: "Allow location", role: .primary, ...)` | `PrimaryTextAction(title: "Allow location", ...) { ... }` | Primary action. |
| 2 | `GlassButton(title: "Not now", role: .secondary, ...)` | `SecondaryTextAction(title: "Not now", ...) { ... }` | Secondary skip action. |
| 3 | `.font(.subheadline)` | `.font(theme.typography.body)` | Borderless body token. |
| 4 | `.foregroundStyle(.secondary)` | `.foregroundColor(theme.colors.textSecondary)` | Theme color. |

#### Dark Mode Considerations
- Both button variants read from theme — automatically correct per mode

---

### 3.10 SignupInterestsView.swift

**Path**: `ios-app/Muses3/Features/Authentication/Signup/Views/Interests/SignupInterestsView.swift`

#### Current Glass Usage
- `GlassTag(title:role:isSelected:isEnabled:)` — interest/category tags
- `GlassListContainer { ... }` — wraps scrollable tag lists
- `GlassButton(title: "Continue", role: .primary, ...)` — submit action

#### Current Inline Styling
- Fixed widths for side panel (`theme.spacing.sidePanelWidth`)
- Custom two-pane layout structure

#### Refactoring Steps

| # | Current Code | Replacement | Notes |
|---|-------------|-------------|-------|
| 1 | `GlassTag(title: category, role: .selection, isSelected: ...)` | `SelectionText(title: category, isSelected: ...) { ... }` | Text-only selection with weight/tint active state. |
| 2 | `GlassTag(title: interest, role: .selection, isSelected: ...)` | `SelectionText(title: interest, isSelected: ...) { ... }` | Same for interest tags. |
| 3 | `GlassListContainer { ... }` | `BorderlessListRow { ... }` | Vertical rhythm, optional QuietDivider separators. |
| 4 | `GlassButton(title: "Continue", role: .primary, ...)` | `PrimaryTextAction(title: "Continue", ...) { ... }` | Text action. |
| 5 | `theme.spacing.sidePanelWidth` (fixed widths) | `theme.spacing.sidePanelWidth` | Keep — this is a layout value, not visual. Ensure `ThemeSpacing` still has `sidePanelWidth`. |

**FashionTagPillGlass.swift** — refactor to borderless tag styling:
- Remove pill shape (`.glassPill()`)
- Use text-only with tint for selected state
- Rename to `FashionTagText.swift` or update in-place

#### Dark Mode Considerations
- `SelectionText` active tint uses `theme.colors.accent` (adapts per mode)
- Category list background relies on spacing, not fills — works in both modes

---

### 3.11 SignupRoleView.swift

**Path**: `ios-app/Muses3/Features/Authentication/Signup/Views/Role/SignupRoleView.swift`

#### Current Glass Usage
- `GlassTag(title: role, role: .selection, isSelected: ...)` — role selection tags
- `GlassCard { ... }` — `RoleInfoCardView` wrapper
- `GlassButton(title: "Continue", role: .primary, ...)` — submit action
- `GlassButton(title: "Learn more about roles", role: .inline, ...)` — inline link

#### Current Inline Styling
- TabView `.tabViewStyle(.page(indexDisplayMode: .always))` — carousel for role info
- `Divider()` inside card content
- `.frame(minHeight: 250, maxHeight: 280)` — card sizing

#### Refactoring Steps

| # | Current Code | Replacement | Notes |
|---|-------------|-------------|-------|
| 1 | `GlassTag(title: role, role: .selection, isSelected: ...)` | `SelectionText(title: role, isSelected: ...) { ... }` | Text selection with weight/underline. |
| 2 | `GlassCard { ... }` in `RoleInfoCardView` | `BorderlessCard { ... }` | Minimal container with spacing, no heavy shadow. |
| 3 | `GlassButton(title: "Continue", role: .primary, ...)` | `PrimaryTextAction(title: "Continue", ...) { ... }` | Text action. |
| 4 | `GlassButton(title: "Learn more about roles", role: .inline, ...)` | `SecondaryTextAction(title: "Learn more about roles") { ... }` with `.inline` role | Text-only inline link. |
| 5 | TabView carousel | **Keep unchanged** | Layout/UX — only update card styling inside. |
| 6 | `Divider()` inside card | `QuietDivider()` | Use borderless subtle divider. |
| 7 | `.frame(minHeight: 250, maxHeight: 280)` | **Keep unchanged** | Layout constraint. |

#### Dark Mode Considerations
- `BorderlessCard` uses `theme.colors.surface` for very subtle background (adapts per mode)
- Text inside cards uses `theme.colors.textPrimary` and `theme.colors.textSecondary`

---

### 3.12 SignupProfilePhotoView.swift

**Path**: `ios-app/Muses3/Features/Authentication/Signup/Views/ProfilePhoto/SignupProfilePhotoView.swift`

#### Current Glass Usage
- `GlassCard(title:subtitle:) { ... }` — main photo card
- `GlassButton(title: "Upload profile photo", role: .secondary, ...)` — upload
- `GlassButton(title: "Not now", role: .secondary, ...)` — skip
- `GlassButton(title: "Continue", role: .primary, ...)` — submit
- `GlassButton(title: "Cancel", role: .secondary, ...)` — cancel edit
- `GlassButton(title: "Save", role: .primary, ...)` — save edit

#### Current Inline Styling
- `Color.black.opacity(0.6)` — photo editor overlay
- `Circle().stroke(theme.colors.iconButtonStroke, lineWidth: 1)` — avatar border
- `.background(Circle().fill(theme.colors.iconButtonFill))` — avatar background
- `.foregroundColor(theme.colors.textPrimary.opacity(0.72))` — placeholder icon

#### Refactoring Steps

| # | Current Code | Replacement | Notes |
|---|-------------|-------------|-------|
| 1 | `GlassCard(title:subtitle:) { ... }` | `BorderlessCard(title:subtitle:) { ... }` | Minimal card with spacing. |
| 2 | `GlassButton(title: "Upload/Choose", role: .secondary, ...)` | `SecondaryTextAction(title: "...", ...) { ... }` | Secondary action. |
| 3 | `GlassButton(title: "Not now", role: .secondary, ...)` | `SecondaryTextAction(title: "Not now", ...) { ... }` | Secondary skip. |
| 4 | `GlassButton(title: "Continue", role: .primary, ...)` | `PrimaryTextAction(title: "Continue", ...) { ... }` | Primary action. |
| 5 | `GlassButton(title: "Cancel/Save", ...)` (editor) | `SecondaryTextAction` / `PrimaryTextAction` | Editor buttons. |
| 6 | `Color.black.opacity(0.6)` (editor overlay) | `theme.colors.overlay` | Use theme overlay color — adapts per mode. |
| 7 | `Circle().stroke(theme.colors.iconButtonStroke, lineWidth: 1)` | `Circle().stroke(theme.colors.dividerSubtle, lineWidth: 0.5)` | Subtler border. |
| 8 | `.background(Circle().fill(theme.colors.iconButtonFill))` | `.background(Circle().fill(theme.colors.surface))` | Use surface color for avatar background. |
| 9 | `.foregroundColor(theme.colors.textPrimary.opacity(0.72))` | `.foregroundColor(theme.colors.textMuted)` | Use muted token. |
| 10 | Photo editor gestures (pinch, drag) | **Keep unchanged** | Functional UX. |
| 11 | Circle clip for preview | **Keep unchanged** | Functional. |

#### Dark Mode Considerations
- Editor overlay `theme.colors.overlay` — darker in dark mode for adequate contrast
- Avatar placeholder uses `theme.colors.textMuted` — visible in both modes
- Photo preview is user content — unaffected by theme

---

### 3.13 SignupGuidelinesView.swift

**Path**: `ios-app/Muses3/Features/Authentication/Signup/Views/Guidelines/SignupGuidelinesView.swift`

#### Current Glass Usage
- `GlassCard(title:subtitle:) { ... }` — guidelines card
- `GlassListContainer { ... }` — scrollable rules list
- `GlassButton(title: "Accept", role: .primary, ...)` — accept action

#### Current Inline Styling
- Checkbox: `Image(systemName: "checkmark.square.fill"/"square").font(.system(size: 16, weight: .medium))`
- Legal text: `.font(.system(size: 12, weight: .regular))`
- `.foregroundColor(theme.colors.textPrimary)` — already using theme

#### Refactoring Steps

| # | Current Code | Replacement | Notes |
|---|-------------|-------------|-------|
| 1 | `GlassCard(title:subtitle:) { ... }` | `BorderlessCard(title:subtitle:) { ... }` or `ContentSection { ... }` | Minimal container. |
| 2 | `GlassListContainer { ... }` | `BorderlessListRow { ... }` | Vertical rhythm, optional separators. |
| 3 | `GlassButton(title: "Accept", role: .primary, ...)` | `PrimaryTextAction(title: "Accept", ...) { ... }` | Text action. |
| 4 | Checkbox `.font(.system(size: 16, weight: .medium))` | `.font(theme.typography.label)` | Theme label token. |
| 5 | Legal text `.font(.system(size: 12, weight: .regular))` | `.font(theme.typography.micro)` | Theme micro token. |
| 6 | `NavigationLink("terms and conditions")` | **Keep unchanged** | Functional navigation. |
| 7 | `.frame(height: 290)` (list height) | **Keep unchanged** | Layout constraint. |

#### Dark Mode Considerations
- Checkbox icon uses `theme.colors.textPrimary` — inverts correctly
- Legal link styling uses default NavigationLink tint — works in both modes
- Guideline rule text uses theme colors — adapts per mode

---

### 3.14 SignupVerifyIdentifierView.swift

**Path**: `ios-app/Muses3/Features/Authentication/Signup/Views/VerifyIdentifier/SignupVerifyIdentifierView.swift`

#### Current Glass Usage
- `GlassPanel { ... }` — wraps verification code input
- `GlassButton(title: "Verify", role: .primary, ...)` — submit action
- `GlassButton(title: resendTitle, role: .secondary, ...)` — resend action

#### Current Inline Styling
- `.overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(lineWidth: 1))` — input border
- `.font(.title2).fontWeight(.semibold)` — title
- `.font(.body)` — helper text
- `.foregroundStyle(.red)` — error
- `.foregroundStyle(.orange)` — expired warning
- `.foregroundStyle(.secondary)` — timer/helper text

#### Refactoring Steps

| # | Current Code | Replacement | Notes |
|---|-------------|-------------|-------|
| 1 | `GlassPanel { ... }` | `ContentSection { ... }` | Remove panel. |
| 2 | `GlassButton(title: "Verify", role: .primary, ...)` | `PrimaryTextAction(title: "Verify", ...) { ... }` | Primary. |
| 3 | `GlassButton(title: resendTitle, role: .secondary, ...)` | `SecondaryTextAction(title: resendTitle, ...) { ... }` | Secondary. |
| 4 | `.overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(lineWidth: 1))` | Remove — use `BorderlessInputField` styling | Subtle baseline, no border. |
| 5 | `.font(.title2).fontWeight(.semibold)` | `.font(theme.typography.title)` | Borderless title. |
| 6 | `.font(.body)` | `.font(theme.typography.body)` | Theme body. |
| 7 | `.foregroundStyle(.red)` | `.foregroundColor(theme.colors.destructive)` | Theme color. |
| 8 | `.foregroundStyle(.orange)` | `.foregroundColor(theme.colors.warning)` | Theme warning. |
| 9 | `.foregroundStyle(.secondary)` | `.foregroundColor(theme.colors.textSecondary)` | Theme color. |

**VerificationCodeTextField** — UIViewRepresentable. Keep internal logic. Update container styling only.

#### Dark Mode Considerations
- Warning/expired colors use theme tokens — adapt per mode
- Timer text uses `theme.colors.textSecondary` — visible in both modes

---

### 3.15 EmailVerificationView.swift

**Path**: `ios-app/Muses3/Features/Authentication/EmailVerification/EmailVerificationView.swift`

#### Current Glass Usage
None — uses standard SwiftUI controls exclusively.

#### Current Inline Styling
- `.textFieldStyle(.roundedBorder)` — standard SwiftUI text field
- `.buttonStyle(.borderedProminent)` — standard SwiftUI button
- `.font(.title).fontWeight(.bold)` — title
- `.font(.subheadline)` — helper text
- `.foregroundColor(.red)` — error
- `.foregroundColor(.green)` — success
- `.foregroundColor(.orange)` — expired warning
- `.foregroundColor(.secondary)` — timer
- `.padding(.horizontal, 40)` — field padding
- `.font(.title2)` — code input
- `.font(.footnote)` — messages

#### Refactoring Steps

| # | Current Code | Replacement | Notes |
|---|-------------|-------------|-------|
| 1 | `TextField("123456", text: $code).textFieldStyle(.roundedBorder)` | `BorderlessInputField` with numeric keyboard | Remove rounded border, use subtle baseline. |
| 2 | `Button { ... }.buttonStyle(.borderedProminent)` | `PrimaryTextAction(title: "Verify", ...) { ... }` | Text action. |
| 3 | `.font(.title).fontWeight(.bold)` | `.font(theme.typography.display)` | Borderless display (or title depending on visual weight needed). |
| 4 | `.font(.subheadline)` | `.font(theme.typography.body)` | Borderless body. |
| 5 | `.foregroundColor(.red)` | `.foregroundColor(theme.colors.destructive)` | Theme color. |
| 6 | `.foregroundColor(.green)` | `.foregroundColor(theme.colors.success)` | Theme success color. |
| 7 | `.foregroundColor(.orange)` | `.foregroundColor(theme.colors.warning)` | Theme warning color. |
| 8 | `.foregroundColor(.secondary)` | `.foregroundColor(theme.colors.textSecondary)` | Theme color. |
| 9 | `.padding(.horizontal, 40)` | Use `ContentRail` or `theme.spacing.rail` | Consistent horizontal margins. |
| 10 | `.font(.title2)` (code input) | `.font(theme.typography.title)` | Theme title for prominent code input. |
| 11 | `.font(.footnote)` | `.font(theme.typography.micro)` | Theme micro. |
| 12 | `Button("Resend Code") { ... }.font(.footnote)` | `SecondaryTextAction(title: "Resend Code") { ... }` | Text action with `.inline` role. |
| 13 | `ProgressView()` inside button | **Keep unchanged** | Functional loading indicator. |
| 14 | Add `ScreenContainer` wrapper | Wrap in `ScreenContainer { ... }` | Currently missing — add for consistent background. |

#### Dark Mode Considerations
- This view currently has **no theme awareness** — all colors are hardcoded. The refactoring adds full theme support, making dark mode work correctly for the first time.
- `theme.colors.background` provides the correct canvas
- All semantic colors (`destructive`, `success`, `warning`) are defined per theme

---

### 3.16 PhoneVerificationView.swift

**Path**: `ios-app/Muses3/Features/Authentication/PhoneVerification/PhoneVerificationView.swift`

#### Current Glass Usage
None — uses standard SwiftUI controls.

#### Current Inline Styling
Identical pattern to EmailVerificationView: `.textFieldStyle(.roundedBorder)`, `.buttonStyle(.borderedProminent)`, hardcoded `.foregroundColor(.red/.green/.orange/.secondary)`

#### Refactoring Steps
**Identical to EmailVerificationView (3.15)** — same component swaps and token replacements:

| # | Current Code | Replacement |
|---|-------------|-------------|
| 1 | `TextField(...).textFieldStyle(.roundedBorder)` | `BorderlessInputField` |
| 2 | `Button { ... }.buttonStyle(.borderedProminent)` | `PrimaryTextAction(...)` |
| 3 | `.font(.title).fontWeight(.bold)` | `.font(theme.typography.display)` |
| 4 | `.font(.subheadline)` | `.font(theme.typography.body)` |
| 5 | `.foregroundColor(.red)` | `.foregroundColor(theme.colors.destructive)` |
| 6 | `.foregroundColor(.green)` | `.foregroundColor(theme.colors.success)` |
| 7 | `.foregroundColor(.orange)` | `.foregroundColor(theme.colors.warning)` |
| 8 | `.foregroundColor(.secondary)` | `.foregroundColor(theme.colors.textSecondary)` |
| 9 | `Button("Resend Code") { ... }` | `SecondaryTextAction(...)` |
| 10 | Add `ScreenContainer` wrapper | Wrap in `ScreenContainer { ... }` |

#### Dark Mode Considerations
Same as EmailVerificationView — refactoring adds theme support for the first time.

---

### 3.17 VerificationMethodSelectionView.swift

**Path**: `ios-app/Muses3/Features/Authentication/VerificationMethodSelection/VerificationMethodSelectionView.swift`

#### Current Glass Usage
None — uses standard SwiftUI `Button` controls.

#### Current Inline Styling
- `.font(.title)` — title
- `.foregroundColor(.red)` — error
- Default `Button` styling (no explicit `.buttonStyle`)
- `.padding()` — outer padding

#### Refactoring Steps

| # | Current Code | Replacement | Notes |
|---|-------------|-------------|-------|
| 1 | `Button("Verify with Email") { ... }` | `SelectionText(title: "Verify with Email", isSelected: false) { ... }` or `PrimaryTextAction` | Method selection as text-based options. |
| 2 | `Button("Verify with Phone") { ... }` | `SelectionText(title: "Verify with Phone", isSelected: false) { ... }` or `SecondaryTextAction` | Second option. |
| 3 | `.font(.title)` | `.font(theme.typography.title)` | Theme title. |
| 4 | `.foregroundColor(.red)` | `.foregroundColor(theme.colors.destructive)` | Theme color. |
| 5 | `.padding()` | Use `ScreenContainer` with `ContentRail` | Consistent screen wrapper and margins. |
| 6 | `Text("Choose how you would like...")` (no font specified) | `.font(theme.typography.body).foregroundColor(theme.colors.textSecondary)` | Add explicit styling. |
| 7 | Add `ScreenContainer` wrapper | Wrap in `ScreenContainer { ... }` | Currently missing. |

#### Dark Mode Considerations
- Same as verification views — refactoring adds theme support for the first time.

---

### 3.18 PrivacyPolicyPlaceholderView.swift

**Path**: `ios-app/Muses3/Features/Authentication/Signup/Views/Legal/PrivacyPolicyPlaceholderView.swift`

#### Current Glass Usage
- `GlassCard(title: "Privacy Policy", subtitle: "Placeholder") { ... }` — content wrapper

#### Current Inline Styling
Already uses `theme.typography.body`, `theme.colors.textPrimary` — minimal inline.

#### Refactoring Steps

| # | Current Code | Replacement | Notes |
|---|-------------|-------------|-------|
| 1 | `GlassCard(title:subtitle:) { ... }` | `BorderlessCard(title:subtitle:) { ... }` or `ContentSection { ... }` | Minimal container. |

#### Dark Mode Considerations
- Already uses theme tokens — will work correctly once card is swapped.

---

### 3.19 TermsAndConditionsPlaceholderView.swift

**Path**: `ios-app/Muses3/Features/Authentication/Signup/Views/Legal/TermsAndConditionsPlaceholderView.swift`

#### Current Glass Usage
- `GlassCard(title: "Terms and Conditions", subtitle: "Placeholder") { ... }` — content wrapper

#### Current Inline Styling
Already uses `theme.typography.body`, `theme.colors.textPrimary` — minimal inline.

#### Refactoring Steps

| # | Current Code | Replacement | Notes |
|---|-------------|-------------|-------|
| 1 | `GlassCard(title:subtitle:) { ... }` | `BorderlessCard(title:subtitle:) { ... }` or `ContentSection { ... }` | Minimal container. |

#### Dark Mode Considerations
- Same as PrivacyPolicyPlaceholderView.

---

### 3.20 SignupHeader.swift (Shared Component)

**Path**: `ios-app/Muses3/Features/Authentication/Signup/Components/SignupHeader.swift`

#### Current Glass Usage
- `GlassStepIndicator(currentStep:totalSteps:)` — step progress dots
- Uses `RoleStyleResolver` with glass theme for back button styling
- Shadow via theme elevation tokens

#### Current Inline Styling
- Back button styled via `RoleStyleResolver.resolve(theme:role:state:)` → glass-oriented colors
- Shadow from `theme.elevation` properties

#### Refactoring Steps

| # | Current Code | Replacement | Notes |
|---|-------------|-------------|-------|
| 1 | `GlassStepIndicator(currentStep:totalSteps:)` | `BorderlessStepIndicator(currentStep:totalSteps:)` | "Step X of Y" text + thin progress bar. |
| 2 | `RoleStyleResolver` back button styling | Update resolver or add borderless path | Back button should use `theme.colors.textSecondary` with `.navigation` role — no filled capsule. |
| 3 | Shadow/elevation on header | **Remove** | Borderless uses no header shadows. |
| 4 | Font references | Theme typography tokens | `theme.typography.label` for navigation text. |

#### Dark Mode Considerations
- Step indicator bar color uses `theme.colors.accent` and `theme.colors.track`
- Back button color from theme adapts per mode

---

### 3.21 FeatureSurfacePlaceholderViews.swift

**Path**: `ios-app/Muses3/Application/AppRoot/FeatureSurfacePlaceholderViews.swift`

#### Current Glass Usage
None

#### Current Inline Styling
- `.font(.title2).fontWeight(.semibold)` — title
- `.font(.footnote).foregroundStyle(.secondary)` — subtitle

#### Refactoring Steps

| # | Current Code | Replacement | Notes |
|---|-------------|-------------|-------|
| 1 | `.font(.title2).fontWeight(.semibold)` | `.font(theme.typography.title)` | Borderless title. |
| 2 | `.font(.footnote)` | `.font(theme.typography.micro)` | Borderless micro. |
| 3 | `.foregroundStyle(.secondary)` | `.foregroundColor(theme.colors.textSecondary)` | Theme color. |
| 4 | Add `@Environment(\.theme)` | Required for theme access | Currently not injected. |

#### Dark Mode Considerations
- Adding theme access makes this view dark-mode-aware for the first time.

---

## 6. Phase 4 — Documentation Updates (BorderlessUISystem/)

All 7 files in `BorderlessUISystem/` are **completely rewritten** to document the borderless system:

### File-by-file Content Changes

| File | Key Content Changes |
|------|-------------------|
| **DesignSystem.txt** | Replace glass architecture with borderless 7-layer system. Reference `BorderlessCanvas`, `ContentRail`, `ActiveLine`, `MetricRing`, `QuietDivider`. Remove glass surface/pill/capsule references. Document `Tokens → Primitives → Components → Layout → Roles → Screens` stack. |
| **ThemeEngine.txt** | Add `motion` + `density` token groups. Replace `DarkGlassTheme` primary with `BorderlessLightTheme`/`BorderlessDarkTheme`. Add `BorderlessEditorialTheme`, `BorderlessDenseTheme` as future variants. Document light/dark mode switching. Remove glass-specific color descriptions. |
| **ViewRoleSystem.txt** | Update `RoleStyleResolver` docs to describe borderless role mapping: roles → font weight, opacity, underline visibility, spacing emphasis, subtle tint. NOT filled capsules/strokes. Add borderless role mapping table from PDF. Document `inline` role. |
| **ComponentLibrary.txt** | Replace all `Glass*` component docs with borderless equivalents: `ContentSection`, `SelectionText`, `PrimaryTextAction`, `SecondaryTextAction`, `BorderlessStepIndicator`, `BorderlessInputField`, `BorderlessMetric`, `BorderlessListRow`, `BorderlessProfileHeader`, `BorderlessCard`. Include migration mapping table. |
| **LayoutLayer.txt** | Add `SafeAreaActionBar` documentation. Update `ScreenContainer` to reference `BorderlessCanvas`. Document `ContentRail` integration. Note that layout structure (VStacks, HStacks, frames) is unchanged. |
| **ScreenContainer.txt** | Update pattern to show borderless composition: `BorderlessCanvas` background, `ContentRail` margins, `theme.spacing.section` for vertical rhythm. Reference spacing tokens instead of glass-specific values. |
| **StylingGuide.txt** | **Complete rewrite**: whitespace-driven hierarchy, typographic guidelines (display/title/subtitle/body/label/micro/metric/action), spacing guidelines (section/cluster/inset/rail), motion guidelines (quick/regular/settling/pressScale/activeTransition), density guidelines (compact/comfortable/spacious). Remove glass surface/glow/gradient rules. Document the ProfileView3 reference patterns. |

---

## 7. Phase 5 — Xcode Project File Update

The Xcode `.pbxproj` file must be updated to include all new files in the build target.

### New files to add to project

**Tokens** (2 new files):
- `ios-app/Muses3/UI/DesignSystem/Tokens/MotionTokens.swift`
- `ios-app/Muses3/UI/DesignSystem/Tokens/DensityTokens.swift`

**Primitives** (5 new files):
- `ios-app/Muses3/UI/DesignSystem/Primitives/BorderlessCanvas.swift`
- `ios-app/Muses3/UI/DesignSystem/Primitives/ContentRail.swift`
- `ios-app/Muses3/UI/DesignSystem/Primitives/ActiveLine.swift`
- `ios-app/Muses3/UI/DesignSystem/Primitives/MetricRing.swift`
- `ios-app/Muses3/UI/DesignSystem/Primitives/QuietDivider.swift`

**Components** (10 new files):
- `ios-app/Muses3/UI/Components/Borderless/ContentSection.swift`
- `ios-app/Muses3/UI/Components/Borderless/SelectionText.swift`
- `ios-app/Muses3/UI/Components/Borderless/PrimaryTextAction.swift`
- `ios-app/Muses3/UI/Components/Borderless/SecondaryTextAction.swift`
- `ios-app/Muses3/UI/Components/Borderless/BorderlessStepIndicator.swift`
- `ios-app/Muses3/UI/Components/Borderless/BorderlessInputField.swift`
- `ios-app/Muses3/UI/Components/Borderless/BorderlessMetric.swift`
- `ios-app/Muses3/UI/Components/Borderless/BorderlessListRow.swift`
- `ios-app/Muses3/UI/Components/Borderless/BorderlessProfileHeader.swift`
- `ios-app/Muses3/UI/Components/Borderless/BorderlessCard.swift`

**Theme files** (3 new files):
- `ios-app/Muses3/UI/ThemeEngine/Themes/BorderlessLightTheme.swift`
- `ios-app/Muses3/UI/ThemeEngine/Themes/BorderlessDarkTheme.swift`
- `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeMotion.swift`
- `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeDensity.swift`

**Layout** (1 new file):
- `ios-app/Muses3/UI/Layout/Containers/SafeAreaActionBar.swift`

**Total: 22 new Swift files**

---

## 8. Execution Order

```
Phase 0  →  Rename NewUISystem/ → BorderlessUISystem/
             (Git rename, update references)

Phase 1  →  Foundation: Tokens, Primitives, Theme, Roles
             1A. Update/create token files
             1B. Create borderless primitives
             1C. Update ThemeProtocol, ThemeColors, ThemeTypography, ThemeSpacing, ThemeElevation
                  Create ThemeMotion, ThemeDensity
                  Create BorderlessLightTheme, BorderlessDarkTheme
                  Update ThemeManager, Environment+Theme
             1D. Update RoleStyleResolver for borderless path

Phase 5  →  Update Xcode .pbxproj
             (Add all new files to build target BEFORE view refactoring)

Phase 2  →  Build borderless components
             ContentSection, SelectionText, PrimaryTextAction, SecondaryTextAction,
             BorderlessStepIndicator, BorderlessInputField, BorderlessMetric,
             BorderlessListRow, BorderlessProfileHeader, BorderlessCard,
             SafeAreaActionBar

Phase 3  →  Refactor views (one at a time, in this order):
             3.20 SignupHeader (shared component — refactor first)
             3.1  LoginView
             3.3  SignupMethodView
             3.4  SignupIdentifierView
             3.5  SignupUsernameView
             3.6  SignupPasswordView
             3.7  SignupDisplayNameView
             3.8  SignupBirthdayView
             3.9  SignupLocationView
             3.10 SignupInterestsView
             3.11 SignupRoleView
             3.12 SignupProfilePhotoView
             3.13 SignupGuidelinesView
             3.14 SignupVerifyIdentifierView
             3.15 EmailVerificationView
             3.16 PhoneVerificationView
             3.17 VerificationMethodSelectionView
             3.18 PrivacyPolicyPlaceholderView
             3.19 TermsAndConditionsPlaceholderView
             3.21 FeatureSurfacePlaceholderViews

Phase 4  →  Final documentation polish
             Rewrite all 7 docs in BorderlessUISystem/
```

---

## 9. Dark Mode & Light Mode Strategy

### Architecture

The borderless design system supports **both light and dark appearance** as a global feature through the theme engine.

#### Theme Variants
| Theme | Appearance | Background | Text Primary | Text Secondary | Accent |
|-------|-----------|------------|-------------|----------------|--------|
| `BorderlessLightTheme` | Light | `.white` | `.black` | `black.opacity(0.6)` | `.black` |
| `BorderlessDarkTheme` | Dark | `Color(white: 0.08)` | `.white` | `white.opacity(0.6)` | `.white` |

#### How It Works

1. **ThemeManager** observes system `ColorScheme` (via `@Environment(\.colorScheme)`)
2. When system appearance changes, `ThemeManager.setTheme()` switches between `BorderlessLightTheme` and `BorderlessDarkTheme`
3. All views read from `@Environment(\.theme)` — they never reference hardcoded colors
4. The `ThemeProtocol` provides all semantic colors, so every view automatically adapts

#### Implementation in ThemeManager
```swift
@MainActor
final class ThemeManager: ObservableObject {
    @Published private(set) var theme: any ThemeProtocol = BorderlessLightTheme()
    @AppStorage("preferredAppearance") var preferredAppearance: String = "system"

    func updateForColorScheme(_ colorScheme: ColorScheme) {
        switch preferredAppearance {
        case "light":  setTheme(BorderlessLightTheme())
        case "dark":   setTheme(BorderlessDarkTheme())
        default:       // "system"
            setTheme(colorScheme == .dark ? BorderlessDarkTheme() : BorderlessLightTheme())
        }
    }
}
```

#### App Entry Point Integration
```swift
@main
struct MusesApp: App {
    @StateObject private var themeManager = ThemeManager()
    @Environment(\.colorScheme) private var colorScheme

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .environment(\.theme, themeManager.theme)
                .onChange(of: colorScheme) { _, newScheme in
                    themeManager.updateForColorScheme(newScheme)
                }
        }
    }
}
```

#### Per-Token Dark Mode Behavior

| Token Category | Light Mode | Dark Mode |
|---------------|------------|-----------|
| `background` | White | Near-black (0.08) |
| `surface` | Light gray (0.97) | Dark gray (0.12) |
| `textPrimary` | Black | White |
| `textSecondary` | Black @ 60% | White @ 60% |
| `textMuted` | Black @ 40% | White @ 40% |
| `accent` | Black | White |
| `activeLine` | Black | White |
| `dividerSubtle` | Black @ 8% | White @ 8% |
| `inputFill` | Black @ 4% | White @ 6% |
| `track` | Black @ 8% | White @ 10% |
| `overlay` | Black @ 60% | Black @ 70% |
| `destructive` | Red | Soft red |
| `success` | Green | Green |
| `warning` | Orange | Orange |

#### Views That Gain Dark Mode Support for the First Time
These views currently have no theme awareness and use hardcoded colors:
- `EmailVerificationView.swift` — hardcoded `.red`, `.green`, `.orange`, `.roundedBorder`
- `PhoneVerificationView.swift` — same hardcoded colors
- `VerificationMethodSelectionView.swift` — hardcoded `.red`, default button styling
- `FeatureSurfacePlaceholderViews.swift` — no theme injection

After migration, all views will fully support both appearances.

---

## 10. Verification Checklist

After migration is complete, verify the following:

### Build
- [ ] `xcodebuild` compiles with zero errors
- [ ] Zero warnings from new borderless files
- [ ] All Glass* files still compile (backward compatibility)

### Visual
- [ ] All views render with whitespace-driven hierarchy instead of glass panels
- [ ] No visible borders, strokes, or heavy shadows on any component
- [ ] Typography hierarchy is clear: display > title > subtitle > body > label > micro
- [ ] Active/selected states use weight + underline + tint (not filled capsules)
- [ ] `MetricRing` renders correctly with animated progress
- [ ] `ActiveLine` appears under selected tabs/tags

### Functional
- [ ] All navigation flows work identically (Login → Signup → Verification → Home)
- [ ] All form submissions work (email, phone, username, password, etc.)
- [ ] All state management works (presenter bindings, flow state, error display)
- [ ] Photo picker and editor gestures work unchanged
- [ ] Date of birth picker works unchanged
- [ ] Verification code input and timers work unchanged

### Theme Switching
- [ ] `ThemeManager` can switch between `BorderlessLightTheme` and `BorderlessDarkTheme` at runtime
- [ ] System appearance change (light ↔ dark) triggers correct theme switch
- [ ] All text colors invert correctly between modes
- [ ] All background colors swap correctly between modes
- [ ] Input fields visible in both modes
- [ ] Error/success/warning colors readable in both modes
- [ ] Photo editor overlay visible in both modes

### Layout
- [ ] Screen structure (VStack/HStack/ScrollView arrangement) unchanged
- [ ] Element positioning and alignment unchanged
- [ ] Scroll behavior unchanged
- [ ] Frame sizes and constraints unchanged
- [ ] Two-pane layout in interests view unchanged
- [ ] TabView carousel in roles view unchanged

---

## 11. Empty/Placeholder Views (No Code Changes)

These files contain only file headers or empty struct bodies — no refactoring needed until they are implemented:

| View | Path |
|------|------|
| FeedView | `Features/Feed/FeedView.swift` |
| PostCellViewData | `Features/Feed/PostCellViewData.swift` |
| ExploreView | `Features/Explore/ExploreView.swift` |
| ExploreGridItemView | `Features/Explore/ExploreGridItemView.swift` |
| ProfileHeaderView | `Features/Profiles/Shared/ProfileHeaderView.swift` |
| ProfileTabsView | `Features/Profiles/Shared/ProfileTabsView.swift` |
| SettingsView | `Features/Settings/SettingsView.swift` |
| NotificationSettingsView | `Features/Settings/NotificationSettingsView.swift` |
| PrivacySettingsView | `Features/Settings/PrivacySettingsView.swift` |
| AnalyticsOptOutView | `Features/Settings/AnalyticsOptOutView.swift` |
| GuidelinesView | `Features/Authentication/GuidelinesAcceptance/GuidelinesView.swift` |

> **When these views are implemented in the future, they must follow the Borderless Design Guide exclusively.** Use only borderless components (`ContentSection`, `SelectionText`, `PrimaryTextAction`, `BorderlessInputField`, etc.) and theme tokens. No glass components, no inline styling, no hardcoded colors.
