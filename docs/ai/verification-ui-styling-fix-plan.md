# Verification UI & Styling Fix Plan

**Date:** 2026-04-14  
**Scope:** Fix black background on verification screens, and resolve all hardcoded / old-system styling conflicts across authentication views.

---

## Context

The app uses a **Borderless Design System** (new) backed by `@Environment(\.theme)` injection. The theme default is `BorderlessLightTheme` (white background, black text). There is also a legacy **Glass** design system still referenced in some components. 

The `ScreenContainer` component is the canonical screen-level background wrapper: it renders `BorderlessCanvas` (which sets `theme.colors.background.ignoresSafeArea()`) for borderless themes. Views that don't use `ScreenContainer` have **no background**, so in a `NavigationStack` they show whatever the navigation stack's system background is — which appears black in some configurations.

---

## Problem Summary

### P1 – BLACK BACKGROUND ON VERIFICATION SCREENS (Critical Bug)

**Files affected:**
- `ios-app/Muses3/Features/Authentication/PhoneVerification/PhoneVerificationView.swift`
- `ios-app/Muses3/Features/Authentication/EmailVerification/EmailVerificationView.swift`
- `ios-app/Muses3/Features/Authentication/VerificationMethodSelection/VerificationMethodSelectionView.swift`

**Root cause:**  
All three views render a plain `VStack` with no background. Every other screen in the auth flow (`LoginView`, `SignupUsernameView`, `SignupRoleView`, `SignupGuidelinesView`, etc.) wraps its content in `ScreenContainer { ... }`, which injects `BorderlessCanvas` and sets `theme.colors.background.ignoresSafeArea()` (white for `BorderlessLightTheme`). The verification views skip this wrapper, so the `NavigationStack` renders them on the system background instead, which appears black.

---

### P2 – HARDCODED COLORS IN BorderlessInputChrome (Shared Component)

**File:** `ios-app/Muses3/UI/Components/BorderlessInputChrome.swift`

**Issues:**
1. Default `activeUnderlineColor: Color = .black` — hardcoded; should be `theme.colors.activeLine`
2. Default `inactiveUnderlineColor: Color = Color(white: 0.82)` — hardcoded; should be `theme.colors.track`
3. Placeholder text: `Color(white: 0.6)` (focused) and `Color(white: 0.75)` (unfocused) — should use `theme.colors.textSecondary` and `theme.colors.textMuted` respectively
4. `.tint(.black)` on the content — should use `theme.colors.accent`

This component is used in:
- `PhoneVerificationView` (both default params)
- `EmailVerificationView` (both default params)
- `SignupUsernameView` (passes explicit `activeUnderlineColor`/`inactiveUnderlineColor` but still gets hardcoded placeholder/tint)
- `SignupDisplayNameView` (both default params)

---

### P3 – HARDCODED `.black` IN SIGNUP VIEWS (Multiple Files)

#### P3a – `SignupGuidelinesView.swift`
`ios-app/Muses3/Features/Authentication/Signup/Views/Guidelines/SignupGuidelinesView.swift`

| Line | Issue | Fix |
|------|-------|-----|
| 26 | `.foregroundColor(.black)` on "Community Guidelines" title | → `theme.colors.textPrimary` |
| 30 | `.foregroundColor(.black)` on subtitle | → `theme.colors.textSecondary` |
| 32 | `indicatorStyle: .black` on `IndicatorStyledScrollView` | → pass no `indicatorStyle` (use `.default`) or make it theme-driven (see P4) |
| 38 | `.foregroundColor(.black)` on rule title | → `theme.colors.textPrimary` |
| 42 | `.foregroundColor(.black)` on rule description | → `theme.colors.textPrimary` |
| 51 | `.environment(\.colorScheme, .light)` force-overrides the system scheme | → **Remove** this line; let the theme drive appearance |
| 63 | `.foregroundColor(.black)` on checkbox icon | → `theme.colors.textPrimary` |
| 96 | `.foregroundColor(.black)` on legal text | → `theme.colors.textPrimary` |
| 106 | `.foregroundColor(.black)` on "as well as the" label | → `theme.colors.textSecondary` |

#### P3b – `SignupUsernameView.swift`
`ios-app/Muses3/Features/Authentication/Signup/Views/Username/SignupUsernameView.swift`

| Line | Issue | Fix |
|------|-------|-----|
| 71 | `.foregroundColor(.black)` on the `TextField` text | → `theme.colors.textPrimary` |

#### P3c – `SignupRoleView.swift` (LearnMoreAboutRolesView + RoleInfoCardView)
`ios-app/Muses3/Features/Authentication/Signup/Views/Role/SignupRoleView.swift`

| Line | Issue | Fix |
|------|-------|-----|
| 86 | `.foregroundStyle(.black)` on "Learn more about roles" title | → `theme.colors.textPrimary` |
| 90 | `.foregroundStyle(.black)` on "Swipe horizontally" subtitle | → `theme.colors.textSecondary` |
| 101 | `.tint(.black)` on `TabView` page indicator | → `theme.colors.accent` |
| 127 | `.foregroundStyle(.black)` on back chevron button | → `theme.colors.textPrimary` |
| 149 | `.foregroundStyle(.black)` on role card title | → `theme.colors.textPrimary` |
| 154 | `.foregroundStyle(.black)` on role description text | → `theme.colors.textPrimary` |
| 162 | `Color.black.opacity(0.16)` as card background fill | → `theme.colors.glassSurface` (already defined in theme as `Color.black.opacity(0.05)` in light / `Color.white.opacity(0.08)` in dark) |

#### P3d – `SignupDisplayNameView.swift` (UIViewRepresentable)
`ios-app/Muses3/Features/Authentication/Signup/Views/DisplayName/SignupDisplayNameView.swift`

The `SignupDisplayNameInputField` is a `UIViewRepresentable`. It hardcodes UIKit colors.

| Line | Issue | Fix |
|------|-------|-----|
| 113-116 | `NSAttributedString` with `UIColor.black` placeholder in `makeUIView` | Add a `textColor: UIColor` parameter to the struct; set `attributedPlaceholder` using it |
| 118 | `textField.textColor = .black` | Use the injected `textColor` parameter |
| 119 | `textField.tintColor = .black` | Use the injected `textColor` parameter |
| 135-138 | `NSAttributedString` with `UIColor.black` placeholder in `updateUIView` | Use the injected `textColor` parameter |

**How to pass theme color into UIViewRepresentable:**  
In `SignupDisplayNameView`, read the theme with `@Environment(\.theme)`, convert `theme.colors.textPrimary` to `UIColor` using `UIColor(theme.colors.textPrimary)`, and pass it to `SignupDisplayNameInputField` as a new `textColor: UIColor` parameter.

#### P3e – `SignupInterestsView.swift`
`ios-app/Muses3/Features/Authentication/Signup/Views/Interests/SignupInterestsView.swift`

| Line | Issue | Fix |
|------|-------|-----|
| 34 | `.foregroundColor(.black)` on interests title | → `theme.colors.textPrimary` |
| 50 | `indicatorStyle: .black` passed to `GlassListContainer` | → Remove (use default `.default`) or make theme-driven (see P4) |

---

### P4 – HARDCODED BLACK SCROLL INDICATOR IN GlassListContainer (Shared Component)

**File:** `ios-app/Muses3/UI/Components/GlassListContainer.swift`

| Line | Issue | Fix |
|------|-------|-----|
| 96 | `customIndicator.backgroundColor = .black` — custom scroll indicator is always black | Add a `indicatorColor: UIColor` parameter (default `UIColor.label`) passed through to the coordinator; set `customIndicator.backgroundColor = indicatorColor` |

When calling `GlassListContainer` from `SignupInterestsView` and `GlassListContainerBackground` is in use, the indicator default `.black` is wrong for dark theme. The cleanest fix is to give the indicator a `UIColor.label` default (adapts to dark/light mode automatically) and let callers override if needed.

---

### P5 – GlassListContainerBackground ALWAYS RENDERS GLASS STYLING

**File:** `ios-app/Muses3/UI/Components/GlassListContainer.swift` (lines 168–181)

The `GlassListContainerBackground` modifier hardcodes white opacity fills/strokes (glass-style), which look out of place on the Borderless Light theme. `GlassListContainer` is used in `SignupInterestsView` on a white background.

**Fix options (choose one):**
- **Option A (minimal):** Accept that `GlassListContainer` is intentionally a glass-aesthetic component; leave its styling but acknowledge the visual contrast on white backgrounds is a design choice.
- **Option B (theme-aware):** Pass `@Environment(\.theme)` into `GlassListContainerBackground` and use `theme.colors.glassSurface` / `theme.colors.glassStroke` / `theme.elevation.borderlessSubtle` instead of hardcoded values.

---

### P6 – ThemeColors DEFAULT PARAMETERS ARE DARK-BIASED (Low Priority, No Bug)

**File:** `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeColors.swift` (lines 50–62)

The `ThemeColors` init has default parameters carrying old glass/dark defaults:
```
background: Color = .black
surface: Color = Color(white: 0.1)
accent: Color = .white
dividerSubtle: Color = .white.opacity(0.08)
activeLine: Color = .white
track: Color = .white.opacity(0.08)
```

These defaults exist for old glass themes that omit these parameters. The `BorderlessLightTheme` and `BorderlessDarkTheme` override all of them explicitly, so there is **no functional bug**. However, the defaults are misleading and could cause a hard-to-diagnose issue if a new theme is added without specifying all parameters.

**Fix:** Change defaults to light-neutral values that at least won't cause invisible text:
```
background: Color = .white
surface: Color = Color(white: 0.97)
accent: Color = .black
dividerSubtle: Color = .black.opacity(0.08)
activeLine: Color = .black
track: Color = .black.opacity(0.16)
```
Or, remove the defaults entirely so all callers are required to provide every value explicitly (this is safer long-term).

---

## Step-by-Step Fix Instructions

Follow these steps **in order**. Each step references exact file paths and line numbers.

---

### STEP 1 — Fix PhoneVerificationView background

**File:** `ios-app/Muses3/Features/Authentication/PhoneVerification/PhoneVerificationView.swift`

Wrap the top-level `VStack` in `ScreenContainer`:

**Before (line 46):**
```swift
var body: some View {
    VStack(spacing: 24) {
        // ... content ...
    }
    .padding()
    .onAppear {
        presenter.onScreenEntered()
    }
}
```

**After:**
```swift
var body: some View {
    ScreenContainer {
        VStack(spacing: 24) {
            // ... content ...
        }
        .padding()
        .onAppear {
            presenter.onScreenEntered()
        }
    }
}
```

> **Note:** `ScreenContainer` already applies `theme.spacing.screenPadding` internally via its `VStack`. You may want to remove the inner `.padding()` to avoid double-padding, or keep it — check visually. The `.onAppear` should stay on the inner `VStack` or be moved to `ScreenContainer` level — either works.

---

### STEP 2 — Fix EmailVerificationView background

**File:** `ios-app/Muses3/Features/Authentication/EmailVerification/EmailVerificationView.swift`

Same change as Step 1 — wrap the top-level `VStack` in `ScreenContainer`:

**Before (line 46):**
```swift
var body: some View {
    VStack(spacing: 24) {
        // ... content ...
    }
    .padding()
    .onAppear {
        presenter.onScreenEntered()
    }
}
```

**After:**
```swift
var body: some View {
    ScreenContainer {
        VStack(spacing: 24) {
            // ... content ...
        }
        .padding()
        .onAppear {
            presenter.onScreenEntered()
        }
    }
}
```

---

### STEP 3 — Fix VerificationMethodSelectionView background

**File:** `ios-app/Muses3/Features/Authentication/VerificationMethodSelection/VerificationMethodSelectionView.swift`

**Before (line 20):**
```swift
var body: some View {
    VStack(spacing: 32) {
        // ... content ...
    }
    .padding()
    .onAppear {
        presenter.onScreenEntered()
    }
}
```

**After:**
```swift
var body: some View {
    ScreenContainer {
        VStack(spacing: 32) {
            // ... content ...
        }
        .padding()
        .onAppear {
            presenter.onScreenEntered()
        }
    }
}
```

---

### STEP 4 — Fix BorderlessInputChrome hardcoded colors

**File:** `ios-app/Muses3/UI/Components/BorderlessInputChrome.swift`

Add `@Environment(\.theme)` and replace all hardcoded colors.

**Full replacement of the file:**

```swift
import SwiftUI

/// Shared borderless input chrome that mirrors the login field visual language.
struct BorderlessInputChrome<Content: View>: View {

    @Environment(\.theme) private var theme

    let placeholder: String
    let textIsEmpty: Bool
    let isFocused: Bool
    let activeUnderlineColor: Color?
    let inactiveUnderlineColor: Color?
    @ViewBuilder let content: () -> Content

    init(
        placeholder: String,
        textIsEmpty: Bool,
        isFocused: Bool,
        activeUnderlineColor: Color? = nil,
        inactiveUnderlineColor: Color? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.placeholder = placeholder
        self.textIsEmpty = textIsEmpty
        self.isFocused = isFocused
        self.activeUnderlineColor = activeUnderlineColor
        self.inactiveUnderlineColor = inactiveUnderlineColor
        self.content = content
    }

    private var resolvedActiveUnderlineColor: Color {
        activeUnderlineColor ?? theme.colors.activeLine
    }

    private var resolvedInactiveUnderlineColor: Color {
        inactiveUnderlineColor ?? theme.colors.track
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .leading) {
                if textIsEmpty {
                    Text(placeholder)
                        .foregroundColor(isFocused ? theme.colors.textSecondary : theme.colors.textMuted)
                        .font(.system(size: isFocused ? 17 : 16))
                        .animation(.easeInOut(duration: 0.2), value: isFocused)
                }

                content()
                    .frame(height: 24)
                    .tint(theme.colors.accent)
            }
            .padding(.bottom, 10)

            Rectangle()
                .fill(isFocused ? resolvedActiveUnderlineColor : resolvedInactiveUnderlineColor)
                .frame(height: isFocused ? 2 : 1)
                .animation(.easeInOut(duration: 0.25), value: isFocused)
        }
    }
}
```

> **Backward compatibility:** The existing callers that pass explicit `activeUnderlineColor` / `inactiveUnderlineColor` (e.g. `SignupUsernameView`) will continue to work because those explicit values take priority over the theme defaults.

---

### STEP 5 — Fix SignupGuidelinesView hardcoded colors

**File:** `ios-app/Muses3/Features/Authentication/Signup/Views/Guidelines/SignupGuidelinesView.swift`

Apply the following replacements:

| Old | New |
|-----|-----|
| `.foregroundColor(.black)` (line 26, title) | `.foregroundColor(theme.colors.textPrimary)` |
| `.foregroundColor(.black)` (line 30, subtitle) | `.foregroundColor(theme.colors.textSecondary)` |
| `IndicatorStyledScrollView(showsIndicators: true, indicatorStyle: .black)` (line 32) | `IndicatorStyledScrollView(showsIndicators: true)` — omit `indicatorStyle`, use `.default` |
| `.foregroundColor(.black)` (line 38, rule title) | `.foregroundColor(theme.colors.textPrimary)` |
| `.foregroundColor(.black)` (line 42, rule description) | `.foregroundColor(theme.colors.textPrimary)` |
| `.environment(\.colorScheme, .light)` (line 51) | **Delete this line entirely** |
| `.foregroundColor(.black)` (line 63, checkbox icon) | `.foregroundColor(theme.colors.textPrimary)` |
| `.foregroundColor(.black)` (line 96, legal text) | `.foregroundColor(theme.colors.textPrimary)` |
| `.foregroundColor(.black)` (line 106, "as well as the") | `.foregroundColor(theme.colors.textSecondary)` |

---

### STEP 6 — Fix SignupUsernameView hardcoded color

**File:** `ios-app/Muses3/Features/Authentication/Signup/Views/Username/SignupUsernameView.swift`

Line 71 — the `TextField` inside `usernameField`:

**Before:**
```swift
.foregroundColor(.black)
```

**After:**
```swift
.foregroundColor(theme.colors.textPrimary)
```

---

### STEP 7 — Fix LearnMoreAboutRolesView and RoleInfoCardView hardcoded colors

**File:** `ios-app/Muses3/Features/Authentication/Signup/Views/Role/SignupRoleView.swift`

In `LearnMoreAboutRolesView`:

| Old | New |
|-----|-----|
| `.foregroundStyle(.black)` (line 86, title) | `.foregroundStyle(theme.colors.textPrimary)` |
| `.foregroundStyle(.black)` (line 90, subtitle) | `.foregroundStyle(theme.colors.textSecondary)` |
| `.tint(.black)` (line 101, TabView) | `.tint(theme.colors.accent)` |
| `.foregroundStyle(.black)` (line 127, back button chevron) | `.foregroundStyle(theme.colors.textPrimary)` |

In `RoleInfoCardView`:

| Old | New |
|-----|-----|
| `.foregroundStyle(.black)` (line 149, role title) | `.foregroundStyle(theme.colors.textPrimary)` |
| `.foregroundStyle(.black)` (line 154, role description) | `.foregroundStyle(theme.colors.textPrimary)` |
| `Color.black.opacity(0.16)` (line 162, card background) | `theme.colors.glassSurface` |

---

### STEP 8 — Fix SignupDisplayNameView UIViewRepresentable hardcoded UIColors

**File:** `ios-app/Muses3/Features/Authentication/Signup/Views/DisplayName/SignupDisplayNameView.swift`

**Step 8a:** In `SignupDisplayNameView`, add a computed property to convert the theme color to UIColor, then pass it to `SignupDisplayNameInputField`:

In the `SignupDisplayNameView` struct, add:
```swift
private var uiTextColor: UIColor {
    UIColor(theme.colors.textPrimary)
}
```

Change the `SignupDisplayNameInputField` call site (around line 37) to pass this color:
```swift
SignupDisplayNameInputField(
    text: Binding(
        get: { presenter.displayNameInput },
        set: { presenter.updateDisplayNameInput($0) }
    ),
    placeholder: "",
    textColor: uiTextColor,      // ← add this
    maximumLength: SignupInputPolicy.maximumDisplayNameLength,
    onFocusChanged: { isFocused in
        isDisplayNameFocused = isFocused
    },
    onLimitExceeded: {
        presenter.displayNameBoundaryMessage = "Display name is limited to \(SignupInputPolicy.maximumDisplayNameLength) characters."
    }
)
```

**Step 8b:** In `SignupDisplayNameInputField` struct, add the `textColor` parameter:

```swift
private struct SignupDisplayNameInputField: UIViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let textColor: UIColor          // ← add this
    let maximumLength: Int
    let onFocusChanged: ((Bool) -> Void)?
    let onLimitExceeded: () -> Void
    // ...
}
```

**Step 8c:** In `makeUIView`, replace hardcoded UIColor.black with `textColor`:

```swift
textField.attributedPlaceholder = NSAttributedString(
    string: placeholder,
    attributes: [.foregroundColor: textColor.withAlphaComponent(0.4)]  // dimmed for placeholder
)
textField.text = text
textField.textColor = textColor
textField.tintColor = textColor
```

**Step 8d:** In `updateUIView`, replace hardcoded UIColor.black with `textColor`:

```swift
uiView.attributedPlaceholder = NSAttributedString(
    string: placeholder,
    attributes: [.foregroundColor: textColor.withAlphaComponent(0.4)]
)
```

**Step 8e:** Pass `textColor` through to the `Coordinator` init as well so the coordinator can use it if needed (it currently doesn't need it, but it's good practice for consistency).

---

### STEP 9 — Fix SignupInterestsView hardcoded color and indicator

**File:** `ios-app/Muses3/Features/Authentication/Signup/Views/Interests/SignupInterestsView.swift`

| Old | New |
|-----|-----|
| `.foregroundColor(.black)` (line 34, title) | `.foregroundColor(theme.colors.textPrimary)` |
| `indicatorStyle: .black` in `GlassListContainer` (line 50) | Remove `indicatorStyle` parameter, use default |

---

### STEP 10 — Fix GlassListContainer hardcoded black indicator (Optional but recommended)

**File:** `ios-app/Muses3/UI/Components/GlassListContainer.swift`

In `IndicatorStyledScrollView.makeUIView` (line 96):

**Before:**
```swift
let customIndicator = UIView(frame: .zero)
customIndicator.backgroundColor = .black
```

**After:**
```swift
let customIndicator = UIView(frame: .zero)
customIndicator.backgroundColor = .label  // adaptive: black in light mode, white in dark mode
```

This makes the indicator automatically adapt to the device color scheme without needing theme injection into a `UIViewRepresentable`.

---

### STEP 11 — Fix ThemeColors dark-biased defaults (Low priority)

**File:** `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeColors.swift`

Change the default parameter values in the `init` (lines 50–62) from dark/glass defaults to light/neutral defaults:

**Before:**
```swift
background: Color = .black,
surface: Color = Color(white: 0.1),
textSecondary: Color = .black.opacity(0.58),
textMuted: Color = .black.opacity(0.74),
accent: Color = .white,
dividerSubtle: Color = .white.opacity(0.08),
destructive: Color? = nil,
success: Color = .green,
warning: Color = .orange,
overlay: Color = .black.opacity(0.6),
inputFill: Color = .white.opacity(0.04),
activeLine: Color = .white,
track: Color = .white.opacity(0.08)
```

**After:**
```swift
background: Color = .white,
surface: Color = Color(white: 0.97),
textSecondary: Color = .black.opacity(0.58),
textMuted: Color = .black.opacity(0.74),
accent: Color = .black,
dividerSubtle: Color = .black.opacity(0.08),
destructive: Color? = nil,
success: Color = .green,
warning: Color = .orange,
overlay: Color = .black.opacity(0.6),
inputFill: Color = .black.opacity(0.04),
activeLine: Color = .black,
track: Color = .black.opacity(0.16)
```

> **Verify:** After this change, check that all existing glass themes (DarkGlassTheme, LightGlassTheme, FrostedGlassTheme, BrandTheme) still explicitly pass all color parameters. If any of these omit a parameter, the changed default would alter their appearance. Do a quick audit by searching for `ThemeColors(` in the codebase.

---

## Verification Checklist

After all steps are complete, verify the following:

- [ ] `PhoneVerificationView` shows a white background when `BorderlessLightTheme` is active
- [ ] `PhoneVerificationView` shows the correct dark background when `BorderlessDarkTheme` is active
- [ ] `EmailVerificationView` shows a white background when `BorderlessLightTheme` is active
- [ ] `EmailVerificationView` shows the correct dark background when `BorderlessDarkTheme` is active
- [ ] `VerificationMethodSelectionView` shows a white background when `BorderlessLightTheme` is active
- [ ] `BorderlessInputChrome` placeholder text is visible (not invisible) on both light and dark themes
- [ ] `BorderlessInputChrome` underline adapts to both light and dark themes
- [ ] Existing callers of `BorderlessInputChrome` that pass explicit underline colors still render correctly
- [ ] `SignupGuidelinesView` all text is visible with no hardcoded `.black`
- [ ] Removing `.environment(\.colorScheme, .light)` from `SignupGuidelinesView` does not break layout
- [ ] `LearnMoreAboutRolesView` all text uses theme colors
- [ ] `SignupDisplayNameView` text field input, cursor, and placeholder are all visible on dark theme
- [ ] `SignupInterestsView` title text uses theme color
- [ ] Scroll indicators in `GlassListContainer` are visible on both light and dark themes
- [ ] All glass-themed views (if any are still in use) still render correctly after `ThemeColors` default changes

---

## Files Changed Summary

| File | Priority | Change Type |
|------|----------|-------------|
| `Features/Authentication/PhoneVerification/PhoneVerificationView.swift` | Critical | Wrap in `ScreenContainer` |
| `Features/Authentication/EmailVerification/EmailVerificationView.swift` | Critical | Wrap in `ScreenContainer` |
| `Features/Authentication/VerificationMethodSelection/VerificationMethodSelectionView.swift` | Critical | Wrap in `ScreenContainer` |
| `UI/Components/BorderlessInputChrome.swift` | High | Add `@Environment(\.theme)`, replace hardcoded colors |
| `Features/Authentication/Signup/Views/Guidelines/SignupGuidelinesView.swift` | Medium | Replace 9 hardcoded `.black` colors, remove forced colorScheme |
| `Features/Authentication/Signup/Views/Username/SignupUsernameView.swift` | Medium | Replace 1 hardcoded `.black` |
| `Features/Authentication/Signup/Views/Role/SignupRoleView.swift` | Medium | Replace 7 hardcoded `.black` / `.tint(.black)` |
| `Features/Authentication/Signup/Views/DisplayName/SignupDisplayNameView.swift` | Medium | Replace UIColor.black with theme-derived color via new parameter |
| `Features/Authentication/Signup/Views/Interests/SignupInterestsView.swift` | Medium | Replace 1 hardcoded `.black`, remove hardcoded indicator style |
| `UI/Components/GlassListContainer.swift` | Low | Replace `UIColor.black` indicator with `UIColor.label` |
| `UI/ThemeEngine/Tokens/ThemeColors.swift` | Low | Update misleading dark-biased default parameters |
