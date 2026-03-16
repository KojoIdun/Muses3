# New UI System Merge Audit

Date: 2026-03-16

## Scope reviewed
- `NewUISystem/StylingGuide.txt`
- `NewUISystem/DesignSystem.txt`
- `NewUISystem/ThemeEngine.txt`
- `NewUISystem/ScreenContainer.txt`
- `NewUISystem/ComponentLibrary.txt`
- `NewUISystem/LayoutLayer.txt`
- `NewUISystem/ViewRoleSystem.txt`
- Relevant implementation files under `ios-app/Muses3/UI/**` and signup interest screen.

## Executive summary
Implementation is **partially complete** but not safely merged.

Critical merge fallout exists:
1. `SignupInterestsView.swift` contains **interleaved duplicate implementations** (two `body` blocks merged together), resulting in malformed structure.
2. Multiple duplicate type names (`GlassButton`, `GlassTag`, `GlassStepIndicator`, `GlassBackground`) exist across `UI/Components` and `UI/DesignSystem`, which is incompatible with file-system-synchronized Xcode target inclusion.
3. Role system exists but is not actually used by `UI/Components/GlassButton.swift` and `UI/Components/GlassTag.swift`, so semantic role layer is not fully integrated.

## Detailed findings

### 1) SignupInterestsView merge corruption (Critical)
- Mixed old/new implementations are fused in one file:
  - First implementation starts with manual `ZStack` + gradient + themed values.
  - A second implementation starts again with `private let outerSpacing` and another `var body` using `ScreenContainer` without closing the first `body` properly.
- Additional interleaving appears in `leftCategoryPane` where old `ScrollView/LazyVStack` and new `GlassListContainer` blocks are both present.

Impact:
- High chance of compile failure / parser errors.
- Even if compile passes after local edits, intent is ambiguous and behavior is undefined.

### 2) Duplicate symbol definitions in file-system-synchronized target (Critical)
The project uses `PBXFileSystemSynchronizedRootGroup`, which auto-includes all Swift files under `Muses3/`.

Duplicate symbols detected in `ios-app/Muses3/UI`:
- `GlassBackground`
- `GlassButton`
- `GlassStepIndicator`
- `GlassTag`

These are each defined in both `UI/DesignSystem/**` and `UI/Components/**`.

Impact:
- Duplicate type declarations in a single module are compile blockers.
- Indicates unresolved branch merge where both "intermediate" and "final" layers were retained.

### 3) Theme engine implemented with divergent contract (Medium)
- `ThemeProtocol` exists and environment injection exists.
- However contract diverges from plan in `NewUISystem/ThemeEngine.txt`:
  - Protocol is named `ThemeProtocol` rather than `AppTheme`.
  - Token shape is feature-specific (`appBackgroundGradient`, `primaryActionFill`, etc.) rather than broader DS naming from spec.

Impact:
- Not a blocker by itself, but increases mismatch between spec docs and usage expectations.

### 4) Role layer not wired into primary components (High)
- `ViewRole`, `RoleState`, `RoleStyleResolver` exist.
- `RoleStyleResolver` uses hardcoded colors and does not read environment theme.
- `UI/Components/GlassButton.swift` defines its own local `enum Role` and does not use `ViewRole`.
- `UI/Components/GlassTag.swift` ignores role resolver entirely.

Impact:
- Role semantics layer exists nominally but not operationally.
- The architecture `Theme -> Roles -> Components` is not actually active.

### 5) Screen container divergence (Medium)
- `ScreenContainer` exists in `UI/Layout/Containers` and provides background/padding.
- But it defines another `GlassBackground` type locally, duplicating DS primitive.

Impact:
- Symbol duplication + layer ambiguity.

## Logical deduction on where conflicts likely happened
Likely conflict set from previous PR chain:
1. `SignupInterestsView.swift` (manual styles branch vs container/theme branch)
2. `UI/Components/*` vs `UI/DesignSystem/Components/*` (both retained)
3. `UI/Layout/Containers/ScreenContainer.swift` and `UI/DesignSystem/Primitives/GlassBackground.swift` (both define `GlassBackground`)
4. Role-aware component migration partially merged, then overwritten by simpler component version.

## Recommended recovery order
1. **Fix compile blockers first**
   - Resolve `SignupInterestsView.swift` to one coherent implementation.
   - Remove/rename duplicate type definitions so each symbol exists once.
2. **Choose a single source of truth per layer**
   - Keep DesignSystem primitives/components OR alias/wrap them from `UI/Components`, but avoid duplicate names.
3. **Complete role wiring**
   - Make `UI/Components/GlassButton` and `GlassTag` consume `ViewRole` + `RoleStyleResolver` + theme.
4. **Stabilize with smoke checks**
   - Parse check for duplicate types.
   - Search for accidental merge artifacts (`<<<<<<<`, duplicate `var body`, duplicated helper names).

## Quick acceptance checklist
- [ ] No duplicate type names under `ios-app/Muses3/UI/**`.
- [ ] `SignupInterestsView.swift` has exactly one `var body` and one coherent tree.
- [ ] `GlassButton` and `GlassTag` use `ViewRole` (not local role enums).
- [ ] Role resolver style values come from theme tokens.
- [ ] `ScreenContainer` reuses DS `GlassBackground` instead of redefining it.
