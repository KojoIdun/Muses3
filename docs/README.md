# Docs Folder Organization

The `docs/` directory is now grouped into topical subfolders while keeping backwards-compatible root-level symlinks for existing tooling/scripts.

## Subfolders
- `architecture/` — architecture frameworks, audits, playbooks, and roadmap docs.
- `observability/` — telemetry and observability plans, maps, audits, and closure reports.
- `compliance/` — SOC 2 and compliance alignment plans/runbooks/evidence.
- `product/` — product/admin platform specifications.
- `ui/` — UI-system merge audits and fix plans.
- `reports/` — synthesized analysis reports.
- `archive/` — raw artifacts and archived error dumps.

## Compatibility note
Root-level filenames remain as symlinks to preserve existing paths used by scripts and references.
