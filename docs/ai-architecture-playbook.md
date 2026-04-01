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

## Definition of done (per phase)
A phase is done only when:
1. listed deliverables are implemented,
2. listed checks pass,
3. no untracked scope drift remains in the manifest,
4. docs are updated with current status.
