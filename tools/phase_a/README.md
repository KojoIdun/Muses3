# Phase A Tooling

This directory contains executable checks used for Phase A structural hardening.

## Checks

### 1) Migration parity

Command:

```bash
python tools/phase_a/check_migration_parity.py
```

Purpose:
- Detect migration files that exist but are not registered in server bootstrap.
- Detect registered migration names that have no corresponding migration file.

Failure means:
- migration governance is out of policy,
- schema rollout behavior may be non-deterministic,
- Phase A WS-A2 is not complete.

---

### 2) Contract authority presence

Command:

```bash
python tools/phase_a/check_contract_authority.py
```

Purpose:
- Ensure the canonical contract artifact (`BackendSchemaSpec.swift`) remains populated.
- Prevent regressions back to an empty/no-authority state.

Failure means:
- contract source of truth was removed or degraded,
- Phase A WS-A1 is not complete.

---

## Recommended usage in local workflow

Run both checks before commit while Phase A is active:

```bash
python tools/phase_a/check_contract_authority.py && \
python tools/phase_a/check_migration_parity.py
```

## Suggested CI integration

Add these checks as required jobs for branches that touch:
- `server/Sources/MusesServer/**`
- `ios-app/Muses3/Domain/Contracts/**`
- `tools/phase_a/**`
