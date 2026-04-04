# Module Activation Framework (Phase A)

This document defines how a module moves from scaffold to production-ready.

## States

1. **Scaffold**
   - Folder and placeholders may exist.
   - Not registered in runtime routes/migrations.
2. **Alpha**
   - Core domain model + migrations + service skeleton exist.
   - Not user-visible by default; may be behind feature flags.
3. **Live**
   - Fully registered, tested, observable, and policy-compliant.

## Promotion Checklist

A module can only move upward if all required items are present.

### Scaffold -> Alpha
- [ ] Domain model file(s) non-placeholder.
- [ ] Migration file(s) authored and policy-classified.
- [ ] DTO contracts defined.
- [ ] Service layer skeleton with explicit error contracts.
- [ ] Owner assigned.

### Alpha -> Live
- [ ] Migrations registered and passing parity checks.
- [ ] Routes registered and passing route parity checks.
- [ ] Contract entries reflected in `BackendSchemaSpec.swift`.
- [ ] Unit/integration tests for critical paths.
- [ ] Observability event coverage mapped.
- [ ] Rollout notes and rollback strategy documented.

## Evidence Requirement

Every promotion must include links to:
- code diffs,
- test output,
- policy checks,
- observability mapping.

No evidence = no promotion.

## Phase A boundary

This framework is complete when:
- checklist is adopted,
- promotion evidence format is used,
- policy checks are running in CI.

After that, stop Phase A and run dedicated Profile design.
