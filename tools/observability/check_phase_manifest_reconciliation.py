#!/usr/bin/env python3
"""
check_phase_manifest_reconciliation.py

Purpose
-------
Validate that the telemetry reshaping manifest in
`docs/telemetry-scalability-extendability-audit.md` is reconciled against the
current repository filesystem.

Why this exists
---------------
The architecture playbook requires "no untracked scope drift" at phase close.
The telemetry audit doc includes a numbered manifest (items 1..74). This script
turns that manifest into an executable check:

1) Parse the manifest section in the audit document.
2) Normalize manifest entries to repository-relative paths.
3) Verify each path exists.
4) Allow explicitly deferred paths via a deferred list file.
5) Fail when missing entries are not deferred.

Usage
-----
python3 tools/observability/check_phase_manifest_reconciliation.py
python3 tools/observability/check_phase_manifest_reconciliation.py \
  --deferred-file observability/catalog/manifest-deferred.txt
python3 tools/observability/check_phase_manifest_reconciliation.py --strict
"""

from __future__ import annotations

import argparse
import dataclasses
import pathlib
import re
import sys
from typing import Iterable


DEFAULT_PLAN_PATH = "docs/telemetry-scalability-extendability-audit.md"
MANIFEST_HEADING = "## Complete file manifest"
SECTION_HEADER_PATTERN = re.compile(r"^###\s+[A-Z]\)")
MANIFEST_ITEM_PATTERN = re.compile(r"^\s*(\d+)\.\s+`([^`]+)`")
COMMENT_SUFFIX_PATTERN = re.compile(r"\s+\(.*\)\s*$")


@dataclasses.dataclass(frozen=True)
class ManifestEntry:
    item_number: int
    raw_path: str
    normalized_path: str
    section: str


@dataclasses.dataclass(frozen=True)
class ManifestCheckResult:
    total_entries: int
    existing_entries: tuple[ManifestEntry, ...]
    missing_entries: tuple[ManifestEntry, ...]
    deferred_entries: tuple[ManifestEntry, ...]
    duplicate_paths: tuple[str, ...]

    @property
    def missing_not_deferred_count(self) -> int:
        deferred_set = {entry.normalized_path for entry in self.deferred_entries}
        return sum(1 for entry in self.missing_entries if entry.normalized_path not in deferred_set)


def _read_text(path: pathlib.Path) -> str:
    try:
        return path.read_text(encoding="utf-8")
    except FileNotFoundError:
        raise SystemExit(f"ERROR: file not found: {path}")


def _normalize_manifest_path(raw_path: str) -> str:
    cleaned = COMMENT_SUFFIX_PATTERN.sub("", raw_path.strip())
    cleaned = cleaned.replace("\\", "/")
    while cleaned.startswith("./"):
        cleaned = cleaned[2:]
    return cleaned


def _extract_manifest_block_lines(doc_text: str) -> list[str]:
    lines = doc_text.splitlines()
    start_index = None
    for idx, line in enumerate(lines):
        if line.strip().startswith(MANIFEST_HEADING):
            start_index = idx + 1
            break

    if start_index is None:
        raise SystemExit(
            f"ERROR: could not find manifest heading '{MANIFEST_HEADING}' in plan document."
        )

    collected: list[str] = []
    for line in lines[start_index:]:
        if line.strip() == "---":
            break
        collected.append(line)
    return collected


def parse_manifest_entries(plan_text: str) -> list[ManifestEntry]:
    block_lines = _extract_manifest_block_lines(plan_text)
    entries: list[ManifestEntry] = []
    current_section = "Unknown section"

    for line in block_lines:
        section_match = SECTION_HEADER_PATTERN.match(line.strip())
        if section_match:
            current_section = line.strip().removeprefix("### ").strip()
            continue

        item_match = MANIFEST_ITEM_PATTERN.match(line)
        if not item_match:
            continue

        item_number = int(item_match.group(1))
        raw_path = item_match.group(2).strip()
        normalized_path = _normalize_manifest_path(raw_path)
        entries.append(
            ManifestEntry(
                item_number=item_number,
                raw_path=raw_path,
                normalized_path=normalized_path,
                section=current_section,
            )
        )

    if not entries:
        raise SystemExit("ERROR: no manifest entries parsed from manifest section.")
    return entries


def _load_deferred_paths(
    deferred_file: pathlib.Path | None,
) -> set[str]:
    if deferred_file is None:
        return set()
    if not deferred_file.exists():
        raise SystemExit(f"ERROR: deferred file not found: {deferred_file}")

    deferred_paths: set[str] = set()
    for raw_line in deferred_file.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue
        deferred_paths.add(_normalize_manifest_path(line))
    return deferred_paths


def _detect_duplicate_paths(entries: Iterable[ManifestEntry]) -> list[str]:
    seen: set[str] = set()
    duplicates: set[str] = set()
    for entry in entries:
        if entry.normalized_path in seen:
            duplicates.add(entry.normalized_path)
        seen.add(entry.normalized_path)
    return sorted(duplicates)


def evaluate_manifest(
    entries: list[ManifestEntry],
    repo_root: pathlib.Path,
    deferred_paths: set[str],
) -> ManifestCheckResult:
    existing: list[ManifestEntry] = []
    missing: list[ManifestEntry] = []
    deferred: list[ManifestEntry] = []

    for entry in entries:
        file_path = repo_root / entry.normalized_path
        if file_path.exists():
            existing.append(entry)
        else:
            missing.append(entry)
            if entry.normalized_path in deferred_paths:
                deferred.append(entry)

    duplicates = _detect_duplicate_paths(entries)

    return ManifestCheckResult(
        total_entries=len(entries),
        existing_entries=tuple(existing),
        missing_entries=tuple(missing),
        deferred_entries=tuple(deferred),
        duplicate_paths=tuple(duplicates),
    )


def _print_section(title: str) -> None:
    print()
    print(title)
    print("-" * len(title))


def print_human_report(result: ManifestCheckResult, strict: bool) -> None:
    _print_section("Manifest reconciliation summary")
    print(f"Total manifest entries: {result.total_entries}")
    print(f"Existing entries:       {len(result.existing_entries)}")
    print(f"Missing entries:        {len(result.missing_entries)}")
    print(f"Deferred missing:       {len(result.deferred_entries)}")
    print(f"Duplicate paths:        {len(result.duplicate_paths)}")
    print(f"Strict mode:            {strict}")

    if result.duplicate_paths:
        _print_section("Duplicate manifest paths")
        for path in result.duplicate_paths:
            print(f"- {path}")

    if result.missing_entries:
        _print_section("Missing manifest entries")
        deferred_set = {entry.normalized_path for entry in result.deferred_entries}
        for entry in result.missing_entries:
            marker = "DEFERRED" if entry.normalized_path in deferred_set else "MISSING"
            print(
                f"- [{marker}] #{entry.item_number:>2} "
                f"{entry.normalized_path} "
                f"(section: {entry.section})"
            )

    if result.deferred_entries:
        _print_section("Deferred entries")
        for entry in result.deferred_entries:
            print(f"- #{entry.item_number:>2} {entry.normalized_path}")

    if not result.missing_entries and not result.duplicate_paths:
        _print_section("Result")
        print("PASS: manifest is fully reconciled (no missing or duplicate entries).")
        return

    if result.missing_not_deferred_count == 0 and not strict and not result.duplicate_paths:
        _print_section("Result")
        print("PASS (with deferred): all missing entries are explicitly deferred.")
        return

    _print_section("Result")
    if result.duplicate_paths:
        print("FAIL: duplicate manifest paths detected.")
    if result.missing_not_deferred_count > 0:
        print(f"FAIL: {result.missing_not_deferred_count} missing entries are not deferred.")
    if strict and result.missing_entries:
        print("FAIL: strict mode treats any missing entry as failure.")


def determine_exit_code(result: ManifestCheckResult, strict: bool) -> int:
    if result.duplicate_paths:
        return 1
    if strict:
        return 1 if result.missing_entries else 0
    return 1 if result.missing_not_deferred_count > 0 else 0


def build_arg_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Validate telemetry plan manifest reconciliation."
    )
    parser.add_argument(
        "--plan",
        default=DEFAULT_PLAN_PATH,
        help=f"Path to telemetry plan markdown (default: {DEFAULT_PLAN_PATH})",
    )
    parser.add_argument(
        "--repo-root",
        default=".",
        help="Repository root used for file existence checks (default: current directory).",
    )
    parser.add_argument(
        "--deferred-file",
        default=None,
        help=(
            "Optional text file listing manifest paths explicitly deferred "
            "(one path per line, '#' comments allowed)."
        ),
    )
    parser.add_argument(
        "--strict",
        action="store_true",
        help="Fail if any manifest entry is missing, even when deferred.",
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_arg_parser().parse_args(argv)

    repo_root = pathlib.Path(args.repo_root).resolve()
    plan_path = (repo_root / args.plan).resolve()
    deferred_file = (
        (repo_root / args.deferred_file).resolve()
        if args.deferred_file is not None
        else None
    )

    plan_text = _read_text(plan_path)
    manifest_entries = parse_manifest_entries(plan_text)
    deferred_paths = _load_deferred_paths(deferred_file)
    result = evaluate_manifest(
        entries=manifest_entries,
        repo_root=repo_root,
        deferred_paths=deferred_paths,
    )
    print_human_report(result, strict=args.strict)
    return determine_exit_code(result, strict=args.strict)


if __name__ == "__main__":
    sys.exit(main())
