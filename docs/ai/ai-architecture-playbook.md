# AI Architecture Playbook

## Purpose
This playbook defines implementation discipline for AI-assisted architecture changes in this repository.

## Core rules
1. **Plan-first execution**: start from an approved architecture plan doc and mark live status as work progresses.
2. **Behavior-preserving refactors first**: when reshaping architecture, prefer delegation/extraction that keeps existing runtime behavior stable.
3. **Single source of truth for contracts**: shared contracts (catalogs, schemas) must be generated from one canonical source.
4. **Incremental rollout**: ship in reversible phases with explicit done criteria.
5. **Proof before merge**: every phase increment must include reproducible checks proving compatibility.

## Required checklist before coding
- Read the active architecture/telemetry plan document.
- Confirm all files in scope are listed in the plan manifest.
- Identify behavior-preservation strategy for the change.
- Define pass/fail checks for the increment.

## Required checklist before completion
- Update plan status (what started, what is still pending).
- Run parity/contract checks relevant to the change.
- Run unit/integration tests when environment permits.
- If tests cannot run due environment limits, document exact reason and impacted test scope.

## Execution cadence guidance (for faster delivery)
- Prefer **larger coherent increments** over many micro-increments when risk is manageable.
- A “coherent increment” should typically:
  1. touch one architectural seam end-to-end (for example validation stage + pipeline + controller call-site + focused tests/docs),
  2. remove duplication and centralize behavior in one authoritative layer,
  3. include a lightweight proof run (parity + one focused test target when available).
- Avoid splitting a single architectural cleanup into many tiny commits unless there is a rollback/safety reason.

## Non-breaking proof template (required in PR/commit summaries)
For each increment, explicitly state:
1. **What behavior is unchanged** (status codes, defaults, runtime precedence rules, persistence contracts).
2. **What changed structurally** (delegation, extraction, centralization, helper consolidation).
3. **What check proves compatibility** (exact command + outcome).
4. **What could not be run** (environment constraint + impacted test scope).

## Definition of done (per phase)
A phase is done only when:
1. listed deliverables are implemented,
2. listed checks pass,
3. no untracked scope drift remains in the manifest,
4. docs are updated with current status.
