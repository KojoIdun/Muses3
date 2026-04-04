# New UI System Conflict-Safe Fix Task Plan

Date: 2026-03-16

## Goal
Fix all issues from `docs/new-ui-merge-audit.md` while allowing you to merge PRs one-by-one with minimal merge conflicts.

## Branch / PR strategy (important)
Use **stacked, file-disjoint PRs** where possible.

- PR-01 is the only one that touches `SignupInterestsView.swift`.
- PR-02 is the only one that deletes/renames duplicate component symbols.
- PR-03 is the only one that updates role contracts and resolver APIs.
- PR-04 is the only one that rewires components to roles.
- PR-05 is cleanup and final consistency checks.

This ordering prevents two open PRs from editing the same files at the same time.

---

## PR-01 — Repair corrupted SignupInterestsView (compile safety first)

### Why first
`SignupInterestsView.swift` currently has interleaved implementations and multiple `body` declarations.

### Files allowed in this PR
- `ios-app/Muses3/Features/Authentication/Signup/Views/Interests/SignupInterestsView.swift`

### Files explicitly forbidden in this PR
- Any file under `ios-app/Muses3/UI/**`

### Tasks
1. Keep exactly **one** `var body` in `SignupInterestsView`.
2. Choose one layout path for now (recommended: current theme-driven variant) and remove interleaved duplicate fragments.
3. Ensure `topBar`, `title`, `mainContent`, `leftCategoryPane`, `rightTagPane`, `bottomControls` each have one coherent implementation.
4. Remove local dead code made obsolete by merge remnants.

### Acceptance checks
- `rg -n '^\s*var body:\s*some View' ios-app/Muses3/Features/Authentication/Signup/Views/Interests/SignupInterestsView.swift` returns only expected count (1 in `SignupInterestsView`, plus any nested local structs if intentional).
- No parser/brace mismatch in the file.

---

## PR-02 — Remove duplicate symbol collisions (UI namespace unification)

### Why second
Duplicate symbols (`GlassButton`, `GlassTag`, `GlassStepIndicator`, `GlassBackground`) across two folders are compile blockers.

### Files allowed in this PR
- `ios-app/Muses3/UI/Components/GlassButton.swift`
- `ios-app/Muses3/UI/Components/GlassTag.swift`
- `ios-app/Muses3/UI/Components/GlassStepIndicator.swift`
- `ios-app/Muses3/UI/Layout/Containers/ScreenContainer.swift`
- `ios-app/Muses3/UI/DesignSystem/Components/GlassButton.swift`
- `ios-app/Muses3/UI/DesignSystem/Components/GlassTag.swift`
- `ios-app/Muses3/UI/DesignSystem/Components/GlassStepIndicator.swift`
- `ios-app/Muses3/UI/DesignSystem/Primitives/GlassBackground.swift`

### Files explicitly forbidden in this PR
- `SignupInterestsView.swift`
- `UI/Roles/**`

### Tasks
1. Pick one source-of-truth per symbol (recommended: keep `UI/Components/*` as public app-facing layer).
2. Convert the non-source layer to wrappers with distinct names **or** remove them.
3. Ensure `ScreenContainer` uses shared background primitive without re-declaring `GlassBackground`.
4. Keep public call sites stable where possible (add typealiases only if needed and non-conflicting).

### Acceptance checks
- Duplicate-type script across `ios-app/Muses3/UI/**/*.swift` reports zero duplicates.
- No references to removed symbols remain.

---

## PR-03 — Normalize role contracts to match semantic architecture

### Why third
Role files exist but currently diverge from the target semantic contract and theme-coupled resolution.

### Files allowed in this PR
- `ios-app/Muses3/UI/Roles/ViewRole.swift`
- `ios-app/Muses3/UI/Roles/RoleState.swift`
- `ios-app/Muses3/UI/Roles/RoleStyleResolver.swift`
- `ios-app/Muses3/UI/ThemeEngine/ThemeProtocol.swift`
- `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeColors.swift`
- `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeElevation.swift`

### Files explicitly forbidden in this PR
- `UI/Components/GlassButton.swift`
- `UI/Components/GlassTag.swift`
- `SignupInterestsView.swift`

### Tasks
1. Make role state model support `isEnabled` + `isSelected` semantics.
2. Update resolver API to accept `(theme, role, state)` and return resolved visual tokens.
3. Ensure resolver avoids hardcoded appearance where theme tokens should drive visuals.
4. Keep role list minimal: primary, secondary, navigation, destructive, selection (+inline if needed).

### Acceptance checks
- Resolver compiles independently.
- No component call-site changes in this PR (pure contract prep).

---

## PR-04 — Wire components to role resolver (behavior integration)

### Why fourth
After contract stabilization, components can safely adopt role-driven styling.

### Files allowed in this PR
- `ios-app/Muses3/UI/Components/GlassButton.swift`
- `ios-app/Muses3/UI/Components/GlassTag.swift`
- Optional: `ios-app/Muses3/UI/Components/GlassStepIndicator.swift` if role-based behavior is required.

### Files explicitly forbidden in this PR
- `SignupInterestsView.swift`
- `UI/Roles/**`

### Tasks
1. Replace local component-specific role enums with shared `ViewRole`.
2. Resolve style via `RoleStyleResolver.resolve(theme:role:state:)`.
3. Preserve existing UX states (`isEnabled`, selection visuals, loading behavior).
4. Keep component initializer migration minimal and backward compatible where possible.

### Acceptance checks
- `GlassButton` and `GlassTag` no longer hardcode independent style logic.
- Role semantics are the style source of truth.

---

## PR-05 — Theme + layout cleanup and final adoption hardening

### Why last
After compile and architecture stability, finish consistency and guardrails.

### Files allowed in this PR
- `ios-app/Muses3/UI/Layout/**`
- `ios-app/Muses3/UI/ThemeEngine/**` (non-contract cleanups)
- `docs/new-ui-merge-audit.md` (mark resolved items)

### Files explicitly forbidden in this PR
- `SignupInterestsView.swift`
- `UI/Components/GlassButton.swift`
- `UI/Components/GlassTag.swift`
- `UI/Roles/**`

### Tasks
1. Ensure layout primitives are thin wrappers only (no duplicate visual primitives).
2. Confirm environment theme injection remains single-source and consistent.
3. Update audit doc checklist with resolved status.
4. Add a short maintenance note for future contributors: “one symbol, one source file”.

### Acceptance checks
- No duplicate symbols.
- No merge markers.
- Audit checklist fully checked.

---

## Cross-PR merge-conflict prevention rules

1. **One-owner rule:** each PR has exclusive ownership of its file set.
2. **No opportunistic edits:** if a file isn’t in that PR’s allowed set, do not touch it.
3. **Rebase each PR after previous merge** before requesting review.
4. **Freeze renames to one PR only** (PR-02).
5. **Keep signatures stable until PR-04** (role wiring phase).

---

## Quick command checklist for every PR

```bash
# 1) No conflict markers
rg -n '^(<<<<<<<|=======|>>>>>>>)' ios-app/Muses3 NewUISystem

# 2) Duplicate type scan (UI only)
python3 - <<'PY'
import re,glob,collections
pat=re.compile(r'^\s*(?:public\s+|internal\s+|private\s+|fileprivate\s+)?(?:final\s+)?(struct|enum|class|protocol)\s+([A-Za-z_][A-Za-z0-9_]*)')
occ=collections.defaultdict(list)
for p in glob.glob('ios-app/Muses3/UI/**/*.swift',recursive=True):
    with open(p) as f:
        for i,l in enumerate(f,1):
            m=pat.match(l)
            if m: occ[m.group(2)].append((p,i))
for n,a in sorted(occ.items()):
    if len(a)>1:
        print(n)
        for p,i in a: print(' ',f'{p}:{i}')
PY

# 3) Focused file-diff gate (verify only expected files changed)
git diff --name-only origin/main...HEAD
```

---

## Suggested execution order to merge safely
1. PR-01
2. PR-02
3. PR-03
4. PR-04
5. PR-05

If any PR introduces a new conflict in files outside its allowed set, close and re-cut immediately.
