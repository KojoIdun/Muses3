# Borderless Design System Migration Plan

## Context

The Muses iOS app currently uses a **glass morphism** design system (dark gradients, translucent panels, glowing borders). The Borderless Design Guide (PDF) mandates a migration to a **borderless** aesthetic — whitespace-driven layouts, typographic hierarchy, and semantic roles replace filled panels, strokes, and shadows. **Layout, functionality, and UX remain unchanged** — only visual styling is refactored.

This plan covers:
1. Renaming `NewUISystem/` → `BorderlessUISystem/` and updating all 7 docs
2. Refactoring the `UI/` folder (tokens, primitives, components, roles, theme)
3. Refactoring **every implemented view** to use borderless components
4. Empty/placeholder views get documented but need no code changes

---

## Current State Summary

### Implemented Views (have actual code)
| View | Glass Components Used | Inline Styling |
|------|----------------------|----------------|
| **LoginView** | GlassPanel, GlassButton | .font, .foregroundStyle, .padding, .strokeBorder |
| **SignupFlowView** | None (router only) | None |
| **SignupMethodView** | GlassTag, GlassButton | .font, .foregroundStyle |
| **SignupIdentifierView** | GlassInputField, GlassPanel, GlassButton | .overlay(RoundedRectangle), .strokeBorder |
| **SignupUsernameView** | GlassButton | Inline field styling, color-reactive borders |
| **SignupPasswordView** | GlassButton | RoundedRectangle fills, color indicators |
| **SignupDisplayNameView** | GlassButton | RoundedRectangle, .fill, character counter |
| **SignupBirthdayView** | GlassPanel, GlassButton | .frame(height:) |
| **SignupLocationView** | GlassButton (x2) | Minimal |
| **SignupInterestsView** | GlassTag, GlassListContainer, GlassButton | Fixed widths |
| **SignupRoleView** | GlassTag, GlassCard, GlassButton | TabView styling |
| **SignupProfilePhotoView** | GlassCard, GlassButton | Color.black.opacity overlays |
| **SignupGuidelinesView** | GlassCard, GlassListContainer, GlassButton | Checkbox styling |
| **SignupVerifyIdentifierView** | GlassButton | .overlay(RoundedRectangle) borders |
| **EmailVerificationView** | None (standard SwiftUI) | .textFieldStyle(.roundedBorder), .buttonStyle(.borderedProminent) |
| **PhoneVerificationView** | None (standard SwiftUI) | .textFieldStyle(.roundedBorder), .buttonStyle(.borderedProminent) |
| **VerificationMethodSelectionView** | None (standard SwiftUI) | .font, .foregroundColor |
| **PrivacyPolicyPlaceholderView** | GlassCard | Minimal |
| **TermsAndConditionsPlaceholderView** | GlassCard | Minimal |
| **AppRootView** | None (router only) | None |
| **FeatureSurfacePlaceholderViews** | None | .font, .foregroundStyle |

### Empty/Placeholder Views (header only, no code)
- FeedView, PostCell, PostDetail
- ExploreView, ExploreGridItemView, CreatorCards
- ProfileHeaderView, ProfileTabsView
- SettingsView, NotificationSettingsView, PrivacySettingsView, AnalyticsOptOutView
- MainTabShellView, SidebarView, GuidelinesView

### Shared Components (have code)
- SignupHeader, SignupSecureInputField, VerificationCodeTextField
- SignupDateOfBirthPicker, MaskedPhoneTextField, FashionTagPillGlass
- LoginUsernameInputField, LoginPasswordInputField

---

## Phase 0: Rename NewUISystem → BorderlessUISystem

**Action:** Rename the folder and update all 7 documentation files.

### Files to rename/move:
- `NewUISystem/` → `BorderlessUISystem/`
- All 7 files inside keep their names but content is rewritten

---

## Phase 1: Foundation — Tokens, Primitives & Theme Updates

### 1A. New/Updated Token Files

**Files to modify:**
- `ios-app/Muses3/UI/DesignSystem/Tokens/ColorTokens.swift` — Add borderless semantic colors: `background` (white/light grey), `textPrimary`, `textSecondary`, `textMuted`, `accent`, `dividerSubtle`, `destructive`. Remove glass-specific surface fills/strokes.
- `ios-app/Muses3/UI/DesignSystem/Tokens/TypographyTokens.swift` — Add borderless scale: `display` (32-40pt bold), `title` (24-28pt semibold), `subtitle` (18-20pt medium), `body` (15-17pt regular), `label` (13-15pt medium), `micro` (11-12pt regular), `metric` (14-16pt semibold), `action` (matches body/label).
- `ios-app/Muses3/UI/DesignSystem/Tokens/SpacingTokens.swift` — Add modular scale: `xs`, `sm`, `md`, `lg`, `xl`, `section`, `cluster`, `inset`, `rail`.
- `ios-app/Muses3/UI/DesignSystem/Tokens/RadiiTokens.swift` — Minimal updates (borderless uses fewer radii).
- `ios-app/Muses3/UI/DesignSystem/Tokens/ElevationTokens.swift` — Reduce/remove heavy shadows.

**New files to create:**
- `ios-app/Muses3/UI/DesignSystem/Tokens/MotionTokens.swift` — `quick`, `regular`, `settling`, `pressScale`, `activeTransition`.
- `ios-app/Muses3/UI/DesignSystem/Tokens/DensityTokens.swift` — `compact`, `comfortable`, `spacious`.

**Glass token files (keep for backward compat during migration):**
- `GlassColorTokens.swift`, `GlassTypographyTokens.swift`, `GlassSpacingTokens.swift`, `GlassElevationTokens.swift` — No changes needed; these will be deprecated after full migration.

### 1B. New Primitives

**New files to create in `ios-app/Muses3/UI/DesignSystem/Primitives/`:**
- `BorderlessCanvas.swift` — Pure background fill (white/light grey), replaces GlassBackground.
- `ContentRail.swift` — Horizontal padding primitive with max width and lateral margins.
- `ActiveLine.swift` — Thin underline for selected/active state indicators.
- `MetricRing.swift` — Circular gauge with animated progress, abbreviated values (K/M/B).
- `QuietDivider.swift` — Subtle, faint divider for when spacing alone isn't enough.

**Existing primitives (keep, no changes):**
- `GlassBackground.swift`, `GlassSurface.swift`, `GlassPill.swift`, `GlassCapsule.swift` — Deprecated after migration.

### 1C. Theme Engine Updates

**Files to modify:**
- `ios-app/Muses3/UI/ThemeEngine/ThemeProtocol.swift` — Add `motion`, `density` properties to protocol. Add borderless-specific semantic token categories.
- `ios-app/Muses3/UI/ThemeEngine/ThemeManager.swift` — Register new borderless themes.
- `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeColors.swift` — Add borderless color properties.
- `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeTypography.swift` — Add borderless typography scale.
- `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeSpacing.swift` — Add borderless spacing scale.
- `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeElevation.swift` — Reduce to minimal elevation.

**New files:**
- `ios-app/Muses3/UI/ThemeEngine/Themes/BorderlessLightTheme.swift` — Primary borderless theme.
- `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeMotion.swift` — Motion token struct.
- `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeDensity.swift` — Density token struct.

### 1D. Role System Updates

**Files to modify:**
- `ios-app/Muses3/UI/Roles/ViewRole.swift` — Ensure `inline` role exists (add if missing).
- `ios-app/Muses3/UI/Roles/RoleStyleResolver.swift` — Create `BorderlessRoleStyleResolver` that maps roles → font weight, opacity, underline visibility, spacing emphasis, subtle tint (NOT filled capsules/strokes).
- `ios-app/Muses3/UI/Roles/RoleState.swift` — No changes expected.

---

## Phase 2: Borderless Components

**New files to create in `ios-app/Muses3/UI/Components/Borderless/`:**

| New Component | Replaces | Key Changes |
|---------------|----------|-------------|
| `ContentSection.swift` | GlassPanel | Vertical spacing + optional title row, no filled panel |
| `SelectionText.swift` | GlassTag | Text-only, active = weight/underline/tint, no pill |
| `PrimaryTextAction.swift` | GlassButton (primary) | High-contrast text, large hit area, `.primary` role |
| `SecondaryTextAction.swift` | GlassButton (secondary) | Lower contrast/weight, `.secondary` role |
| `BorderlessStepIndicator.swift` | GlassStepIndicator | "Step X of Y" + horizontal progress bar |
| `BorderlessInputField.swift` | GlassInputField | Label-first, subtle baseline/low-opacity fill, no borders |
| `BorderlessMetric.swift` | (new) | MetricRing + label for scores/followers |
| `BorderlessListRow.swift` | GlassListContainer | Vertical rhythm, optional separators |
| `BorderlessProfileHeader.swift` | (future profiles) | IdentityStack + MetricRing + metadata cluster |
| `BorderlessCard.swift` | GlassCard | Minimal container with spacing, no heavy shadow |

**Existing glass components (keep, no changes):**
- All `Glass*.swift` files remain untouched for backward compatibility during migration.

### Layout Updates

**Files to modify (minimal — layout stays the same per requirements):**
- `ios-app/Muses3/UI/Layout/Containers/ScreenContainer.swift` — Update to use `BorderlessCanvas` instead of `GlassBackground` when borderless theme is active.

**New file:**
- `ios-app/Muses3/UI/Layout/Containers/SafeAreaActionBar.swift` — Fixed bottom bar for primary actions.

---

## Phase 3: View-by-View Refactoring Plans

**Constraint:** No changes to layout structure, functionality, or user experience. Only swap glass components → borderless components and remove inline styling in favor of token references.

---

### 3.1 LoginView.swift
**Path:** `ios-app/Muses3/Features/Authentication/Login/LoginView.swift`

**Current glass usage:** GlassPanel (wraps inputs), GlassButton (login action)
**Current inline styling:** `.font(.largeTitle)`, `.bold()`, `.font(.footnote)`, `.foregroundStyle(.secondary)`, `.padding(.horizontal)`, `.frame(height: 44)`, `.padding(12)`, `.strokeBorder(lineWidth: 1)`, `.font(.footnote.weight(.semibold))`

**Changes:**
1. Replace `GlassPanel` → `ContentSection` (vertical spacing, no filled panel)
2. Replace `GlassButton` (login) → `PrimaryTextAction` with `.primary` role
3. Replace "Sign Up" button → `SecondaryTextAction` with `.inline` role
4. Replace `.font(.largeTitle).bold()` → `theme.typography.display`
5. Replace `.font(.footnote)` → `theme.typography.micro`
6. Replace `.foregroundStyle(.secondary)` → `theme.colors.textSecondary`
7. Replace input field `.strokeBorder` → `BorderlessInputField` (or update `LoginUsernameInputField`/`LoginPasswordInputField` to use borderless styling)
8. Remove `.frame(height: 44)` hardcoding → use density token

**Sub-components to update:**
- `LoginUsernameInputField.swift` — Replace glass styling with borderless input styling (subtle baseline, no visible border)
- `LoginPasswordInputField.swift` — Same as above

---

### 3.2 SignupFlowView.swift
**Path:** `ios-app/Muses3/Features/Authentication/Signup/SignupFlowView.swift`

**Current glass usage:** None (pure router)
**Changes:** None needed — this is a container/router with no styling.

---

### 3.3 SignupMethodView.swift
**Path:** `ios-app/Muses3/Features/Authentication/Signup/Views/SignupMethod/SignupMethodView.swift`

**Current glass usage:** GlassTag (method selection), GlassButton (continue)
**Current inline styling:** `.font(.title)`, `.foregroundStyle(.secondary)`

**Changes:**
1. Replace `GlassTag` → `SelectionText` (text-only selection, active state via weight/underline)
2. Replace `GlassButton` → `PrimaryTextAction` with `.primary` role
3. Replace `.font(.title)` → `theme.typography.title`
4. Replace `.foregroundStyle(.secondary)` → `theme.colors.textSecondary`

---

### 3.4 SignupIdentifierView.swift
**Path:** `ios-app/Muses3/Features/Authentication/Signup/Views/Identifier/SignupIdentifierView.swift`

**Current glass usage:** GlassInputField, GlassPanel, GlassButton
**Current inline styling:** `.overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(lineWidth: 1))`

**Changes:**
1. Replace `GlassInputField` → `BorderlessInputField` (label-first, subtle baseline)
2. Replace `GlassPanel` → `ContentSection`
3. Replace `GlassButton` → `PrimaryTextAction`
4. Remove `.overlay(RoundedRectangle...)` stroke border → borderless input needs no visible border
5. Keep `MaskedPhoneTextField` component (functional, not visual — but update its container styling)

---

### 3.5 SignupUsernameView.swift
**Path:** `ios-app/Muses3/Features/Authentication/Signup/Views/Username/SignupUsernameView.swift`

**Current glass usage:** GlassButton
**Current inline styling:** Custom inline field with RoundedRectangle fills, color-reactive borders, validation indicator icons

**Changes:**
1. Replace `GlassButton` → `PrimaryTextAction`
2. Replace inline field styling → `BorderlessInputField` with validation state indicator
3. Remove `RoundedRectangle` fill backgrounds → use low-opacity fill or subtle baseline per borderless spec
4. Replace color-reactive border → subtle color change on baseline only (no full border)
5. Keep validation indicator icons (green check, red X, spinner) — these are functional UX

---

### 3.6 SignupPasswordView.swift
**Path:** `ios-app/Muses3/Features/Authentication/Signup/Views/Password/SignupPasswordView.swift`

**Current glass usage:** GlassButton
**Current inline styling:** `RoundedRectangle(cornerRadius: 12).fill(theme.colors.tagUnselectedFill)`, color indicator circles

**Changes:**
1. Replace `GlassButton` → `PrimaryTextAction`
2. Replace `RoundedRectangle.fill(theme.colors.tagUnselectedFill)` → low-opacity fill from borderless tokens
3. Replace `SignupSecureInputField` wrapper styling → borderless input styling (subtle baseline)
4. Keep password requirement indicator circles — functional UX
5. Replace any glass color references → borderless color tokens

**Sub-component:**
- `SignupSecureInputField.swift` — UIViewRepresentable; update container styling only (no visual border)

---

### 3.7 SignupDisplayNameView.swift
**Path:** `ios-app/Muses3/Features/Authentication/Signup/Views/DisplayName/SignupDisplayNameView.swift`

**Current glass usage:** GlassButton
**Current inline styling:** `RoundedRectangle(cornerRadius: 14, style: .continuous)`, character counter

**Changes:**
1. Replace `GlassButton` → `PrimaryTextAction`
2. Replace `RoundedRectangle` container → `BorderlessInputField` wrapper or subtle baseline
3. Replace inline `.font` → borderless typography tokens
4. Keep character counter text — functional UX; style with `theme.typography.micro`

---

### 3.8 SignupBirthdayView.swift
**Path:** `ios-app/Muses3/Features/Authentication/Signup/Views/Birthday/SignupBirthdayView.swift`

**Current glass usage:** GlassPanel, GlassButton
**Current inline styling:** `.frame(height: 220)`

**Changes:**
1. Replace `GlassPanel` → `ContentSection`
2. Replace `GlassButton` → `PrimaryTextAction`
3. Keep `.frame(height: 220)` — layout constraint for picker, not visual styling
4. Keep `SignupDateOfBirthPicker` component unchanged (functional)

---

### 3.9 SignupLocationView.swift
**Path:** `ios-app/Muses3/Features/Authentication/Signup/Views/Location/SignupLocationView.swift`

**Current glass usage:** GlassButton (x2)
**Current inline styling:** Minimal

**Changes:**
1. Replace primary `GlassButton` → `PrimaryTextAction` (Allow Location)
2. Replace secondary `GlassButton` → `SecondaryTextAction` (Skip)
3. Replace any inline font/color → borderless tokens

---

### 3.10 SignupInterestsView.swift
**Path:** `ios-app/Muses3/Features/Authentication/Signup/Views/Interests/SignupInterestsView.swift`

**Current glass usage:** GlassTag, GlassListContainer, GlassButton
**Current inline styling:** Fixed widths for side panel

**Changes:**
1. Replace `GlassTag` → `SelectionText` (text-only interest tags, active via weight/tint)
2. Replace `GlassListContainer` → `BorderlessListRow` (vertical rhythm, optional separators)
3. Replace `GlassButton` → `PrimaryTextAction`
4. Keep two-pane layout structure — layout unchanged
5. Replace fixed width values → spacing tokens

**Sub-component:**
- `FashionTagPillGlass.swift` — Rename/refactor to borderless tag styling (no pill shape, text-only with tint)

---

### 3.11 SignupRoleView.swift
**Path:** `ios-app/Muses3/Features/Authentication/Signup/Views/Role/SignupRoleView.swift`

**Current glass usage:** GlassTag, GlassCard, GlassButton
**Current inline styling:** TabView page style, RoleInfoCardView

**Changes:**
1. Replace `GlassTag` → `SelectionText` (role selection as text with weight/underline)
2. Replace `GlassCard` in RoleInfoCardView → `BorderlessCard` (minimal container, spacing-based)
3. Replace `GlassButton` → `PrimaryTextAction`
4. Keep TabView carousel for role info — layout/UX unchanged
5. Replace inline styling in carousel → borderless tokens

---

### 3.12 SignupProfilePhotoView.swift
**Path:** `ios-app/Muses3/Features/Authentication/Signup/Views/ProfilePhoto/SignupProfilePhotoView.swift`

**Current glass usage:** GlassCard, GlassButton
**Current inline styling:** `Color.black.opacity(0.6)` overlay, circle clips

**Changes:**
1. Replace `GlassCard` → `BorderlessCard`
2. Replace `GlassButton` → `PrimaryTextAction` / `SecondaryTextAction`
3. Keep photo editor overlay with gestures — functional UX
4. Replace `Color.black.opacity(0.6)` → use borderless overlay token
5. Keep circle clip for avatar preview — functional

---

### 3.13 SignupGuidelinesView.swift
**Path:** `ios-app/Muses3/Features/Authentication/Signup/Views/Guidelines/SignupGuidelinesView.swift`

**Current glass usage:** GlassCard, GlassListContainer, GlassButton
**Current inline styling:** Checkbox button styling

**Changes:**
1. Replace `GlassCard` → `BorderlessCard` (or `ContentSection`)
2. Replace `GlassListContainer` → `BorderlessListRow`
3. Replace `GlassButton` → `PrimaryTextAction`
4. Replace checkbox inline styling → borderless tokens
5. Keep NavigationLinks for legal docs — functional

---

### 3.14 SignupVerifyIdentifierView.swift
**Path:** `ios-app/Muses3/Features/Authentication/Signup/Views/VerifyIdentifier/SignupVerifyIdentifierView.swift`

**Current glass usage:** GlassButton
**Current inline styling:** `.overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(lineWidth: 1))`

**Changes:**
1. Replace `GlassButton` → `PrimaryTextAction` (verify), `SecondaryTextAction` (resend)
2. Remove `RoundedRectangle` stroke border → style `VerificationCodeTextField` with borderless input approach (subtle baseline)
3. Replace inline fonts → borderless typography tokens
4. Keep timer/expiry display — functional UX

**Sub-component:**
- `VerificationCodeTextField.swift` — UIViewRepresentable; update container styling only

---

### 3.15 EmailVerificationView.swift
**Path:** `ios-app/Muses3/Features/Authentication/EmailVerification/EmailVerificationView.swift`

**Current glass usage:** None (uses standard SwiftUI)
**Current inline styling:** `.textFieldStyle(.roundedBorder)`, `.buttonStyle(.borderedProminent)`, hardcoded `.foregroundColor(.red/.green/.orange)`

**Changes:**
1. Replace `.textFieldStyle(.roundedBorder)` → `BorderlessInputField`
2. Replace `.buttonStyle(.borderedProminent)` → `PrimaryTextAction`
3. Replace `.font(.title).fontWeight(.bold)` → `theme.typography.title`
4. Replace `.font(.subheadline)` → `theme.typography.body`
5. Replace `.foregroundColor(.red)` → `theme.colors.destructive`
6. Replace `.foregroundColor(.green)` → `theme.colors.accent` (success)
7. Replace `.foregroundColor(.orange)` → `theme.colors.textSecondary` (warning)
8. Replace `.padding(.horizontal, 40)` → `theme.spacing.rail` or `ContentRail`

---

### 3.16 PhoneVerificationView.swift
**Path:** `ios-app/Muses3/Features/Authentication/PhoneVerification/PhoneVerificationView.swift`

**Current glass usage:** None (uses standard SwiftUI)
**Current inline styling:** Same pattern as EmailVerificationView

**Changes:** Identical to EmailVerificationView (3.15) — same component swaps and token replacements.

---

### 3.17 VerificationMethodSelectionView.swift
**Path:** `ios-app/Muses3/Features/Authentication/VerificationMethodSelection/VerificationMethodSelectionView.swift`

**Current glass usage:** None (standard SwiftUI buttons)
**Current inline styling:** `.font(.title)`, `.foregroundColor(.red)`

**Changes:**
1. Replace standard `Button` → `PrimaryTextAction` / `SelectionText` for method options
2. Replace `.font(.title)` → `theme.typography.title`
3. Replace `.foregroundColor(.red)` → `theme.colors.destructive`
4. Replace `.padding()` → borderless spacing tokens

---

### 3.18 PrivacyPolicyPlaceholderView.swift
**Path:** `ios-app/Muses3/Features/Authentication/Signup/Views/Legal/PrivacyPolicyPlaceholderView.swift`

**Current glass usage:** GlassCard
**Changes:** Replace `GlassCard` → `ContentSection` or `BorderlessCard`

---

### 3.19 TermsAndConditionsPlaceholderView.swift
**Path:** `ios-app/Muses3/Features/Authentication/Signup/Views/Legal/TermsAndConditionsPlaceholderView.swift`

**Current glass usage:** GlassCard
**Changes:** Replace `GlassCard` → `ContentSection` or `BorderlessCard`

---

### 3.20 SignupHeader.swift (Shared Component)
**Path:** `ios-app/Muses3/Features/Authentication/Signup/Components/SignupHeader.swift`

**Current styling:** Shadow with theme elevation tokens

**Changes:**
1. Remove shadow/elevation from header → borderless uses no heavy shadows
2. Replace font references → borderless typography tokens
3. Replace color references → borderless color tokens
4. Keep step indicator display — update to use `BorderlessStepIndicator`

---

### 3.21 FeatureSurfacePlaceholderViews.swift
**Path:** `ios-app/Muses3/Application/AppRoot/FeatureSurfacePlaceholderViews.swift`

**Current inline styling:** `.font(.title2)`, `.fontWeight(.semibold)`, `.font(.footnote)`, `.foregroundStyle(.secondary)`

**Changes:**
1. Replace `.font(.title2).fontWeight(.semibold)` → `theme.typography.title`
2. Replace `.font(.footnote)` → `theme.typography.micro`
3. Replace `.foregroundStyle(.secondary)` → `theme.colors.textSecondary`

---

### 3.22 Empty/Placeholder Views (No Code Changes Needed)
These files contain only file headers — no refactoring needed until they are implemented:
- FeedView, PostCell, PostDetail
- ExploreView, ExploreGridItemView, CreatorCards
- ProfileHeaderView, ProfileTabsView
- SettingsView, NotificationSettingsView, PrivacySettingsView, AnalyticsOptOutView
- MainTabShellView, SidebarView, GuidelinesView

When these views are implemented in the future, they must follow the borderless design guide exclusively.

---

## Phase 4: Documentation Updates (BorderlessUISystem/)

Rename `NewUISystem/` → `BorderlessUISystem/` and rewrite all 7 docs:

| File | Key Content Changes |
|------|-------------------|
| `DesignSystem.txt` | Replace glass architecture with borderless layers. Reference BorderlessCanvas, ContentRail, ActiveLine, MetricRing, QuietDivider. Remove glass surface/pill/capsule references. |
| `ThemeEngine.txt` | Add motion + density tokens. Replace DarkGlassTheme with BorderlessLightTheme. Add BorderlessEditorialTheme, BorderlessDenseTheme variants. Remove glass-specific color descriptions. |
| `ViewRoleSystem.txt` | Update RoleStyleResolver to map roles → font weight, opacity, underline visibility (not filled capsules). Add `inline` role. Document borderless role mapping table from PDF. |
| `ComponentLibrary.txt` | Replace all Glass* component docs with Borderless equivalents (ContentSection, SelectionText, PrimaryTextAction, etc.). Include migration mapping table. |
| `LayoutLayer.txt` | Add SafeAreaActionBar. Update ScreenContainer to reference BorderlessCanvas. Document ContentRail integration. |
| `ScreenContainer.txt` | Update pattern to show borderless composition (BorderlessCanvas background). Reference spacing tokens instead of glass-specific values. |
| `StylingGuide.txt` | Complete rewrite: whitespace-driven hierarchy, typography guidelines (display/title/subtitle/body/label/micro/metric/action), spacing guidelines, motion guidelines, density guidelines. Remove glass surface/glow/gradient rules. |

---

## Phase 5: Xcode Project File Update

The Xcode `.pbxproj` file needs to be updated to:
- Add all new Borderless component files to the build target
- Add new token files (MotionTokens, DensityTokens)
- Add new primitive files (BorderlessCanvas, ContentRail, ActiveLine, MetricRing, QuietDivider)
- Add new theme files (BorderlessLightTheme, ThemeMotion, ThemeDensity)
- Add SafeAreaActionBar

---

## Execution Order

1. **Phase 0** — Rename folder, update docs
2. **Phase 1** — Foundation (tokens, primitives, theme, roles)
3. **Phase 2** — Build borderless components
4. **Phase 5** — Update Xcode project references
5. **Phase 3** — Refactor views one at a time (order: Login → Signup flow → Email/Phone verification → Placeholders)
6. **Phase 4** — Final doc polish

---

## Verification

1. **Build** — `xcodebuild` must compile with zero errors
2. **Visual check** — Run in simulator; all views should render with whitespace-driven hierarchy instead of glass panels
3. **Functional check** — All navigation flows, form submissions, and state management work identically
4. **Theme switching** — ThemeManager can switch between borderless variants at runtime
5. **No layout changes** — Screen structure, element positioning, and scroll behavior unchanged
