# Phase A Tooling

This directory contains executable checks used for Phase A structural hardening.

## Checks

### 1) Contract authority presence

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

### 2) Auth endpoint parity

Command:

```bash
python tools/phase_a/check_auth_endpoint_parity.py
```

Purpose:
- Ensure auth endpoints declared in `BackendSchemaSpec.requiredAuthEndpoints`
  match server route registrations in `AuthController`.

Failure means:
- client/server contract drift exists in auth route surface,
- Phase A WS-A1 and WS-A3 are not complete.

---

### 3) Route group parity

Command:

```bash
python tools/phase_a/check_route_group_parity.py
```

Purpose:
- Ensure route groups expected by contract (`expectedRouteGroups`) match controllers mounted by server bootstrap.

Failure means:
- top-level API surface drift exists,
- Phase A WS-A1 and WS-A3 are not complete.

---

### 4) Migration parity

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

Migration policy note:
- Unregistered migration files must be explicitly classified in
  `tools/phase_a/migration_policy_allowlist.txt`.
- Unknown unregistered migrations fail the check.

---

## Recommended usage in local workflow

Run all checks before commit while Phase A is active:

```bash
python tools/phase_a/check_contract_authority.py && \
python tools/phase_a/check_auth_endpoint_parity.py && \
python tools/phase_a/check_route_group_parity.py && \
python tools/phase_a/check_migration_parity.py
```

## Suggested CI integration

Add these checks as required jobs for branches that touch:
- `server/Sources/MusesServer/**`
- `ios-app/Muses3/Domain/Contracts/**`
- `tools/phase_a/**`

## Phase boundary reminder

Even if all checks pass, Phase A ends with structural closeout only.
Do not start Profile implementation automatically; run the dedicated Profile design pass first.
