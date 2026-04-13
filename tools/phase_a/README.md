# Phase A Tooling

This directory contains executable checks used for Phase A structural hardening.

## Mandatory execution order

Run checks in this order so each session starts from reviewed governance context:

1. `preflight_docs_review.py`
2. `phase_a_status_dashboard.py`
3. contract + parity checks

---

## Checks

## Single-command session runner (recommended)

Command:

```bash
python tools/phase_a/run_phase_a_session.py
```

Purpose:
- Executes the full ordered Phase A check sequence.
- Writes a timestamped artifact to `docs/phase-a-session-artifacts/` with command outputs.
- Updates `docs/phase-a-session-artifacts/LATEST.md` to point to the newest run.
- Gives an auditable record of each convergence check session.

---

### 0) Preflight docs review (required first)

Command:

```bash
python tools/phase_a/preflight_docs_review.py
```

Purpose:
- Enforce "review relevant docs before proceeding" as a concrete precondition.
- Verify core governance docs exist and contain required section anchors.

Failure means:
- required Phase A governance docs are missing or incomplete,
- do not proceed with Phase A execution steps.

---

### 1) Phase A status dashboard

Command:

```bash
python tools/phase_a/phase_a_status_dashboard.py
```

Purpose:
- Provide a quick progress snapshot from `docs/phase-a-progress.md`.
- Keep convergence visible (done/pending goals + next deterministic steps).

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

### 3) Auth endpoint parity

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

### 4) Route group parity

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

### 5) Migration parity

Command:

```bash
python tools/phase_a/check_migration_parity.py && \
python tools/phase_a/generate_convergence_report.py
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


### 6) Convergence report generator

Command:

```bash
python tools/phase_a/generate_convergence_report.py
```

Purpose:
- Build `docs/phase-a-convergence-report.md` from progress + latest session evidence.
- Provide a stable, human-readable summary of current heading and next deterministic steps.

---

### 7) Auth checklist integrity guard

Command:

```bash
python tools/phase_a/check_auth_checklist_integrity.py
```

Purpose:
- Enforce auth-checklist round discipline for every iteration:
  - each `Round signal updates` block must include `unstarted`, `in_progress`, and `finished`;
  - each round signal block must have a corresponding `Round non-breakage proof checklist`;
  - each proof checklist must include checked items (explicit proof of non-breakage).
- Fail fast when checklist updates drift from required rollout evidence format.

Optional machine-readable output:

```bash
python tools/phase_a/check_auth_checklist_integrity.py --json
```

Validation scope options:
- default (`--scope latest`): enforce discipline for the most recent round update/checklist pair.
- strict history (`--scope all`): enforce pairing and checklist integrity across all historical rounds.
- latest-date gate (`--require-latest-date today` or `YYYY-MM-DD`): ensure newest round signal block is date-stamped as expected.
- combine latest-date gate with `--scope latest` for a strict “today’s round must be present” workflow.

Round template generation:

```bash
python tools/phase_a/check_auth_checklist_integrity.py --print-template --template-date today --template-label \"describe this pass\"
```

Validator unit tests:

```bash
python -m unittest tools.phase_a.test_check_auth_checklist_integrity
```

---

## Recommended usage in local workflow

```bash
python tools/phase_a/preflight_docs_review.py && \
python tools/phase_a/phase_a_status_dashboard.py && \
python tools/phase_a/check_contract_authority.py && \
python tools/phase_a/check_auth_endpoint_parity.py && \
python tools/phase_a/check_route_group_parity.py && \
python tools/phase_a/check_migration_parity.py && \
python tools/phase_a/generate_convergence_report.py && \
python tools/phase_a/check_auth_checklist_integrity.py
```

## Suggested CI integration

Add these checks as required jobs for branches that touch:
- `server/Sources/MusesServer/**`
- `ios-app/Muses3/Domain/Contracts/**`
- `tools/phase_a/**`
- `docs/phase-a-*.md`

## Phase boundary reminder

Even if all checks pass, Phase A ends with structural closeout only.
Do not start Profile implementation automatically; run the dedicated Profile design pass first.
