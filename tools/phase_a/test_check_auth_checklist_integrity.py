#!/usr/bin/env python3
"""Unit tests for check_auth_checklist_integrity.

Run with:
    python -m unittest tools.phase_a.test_check_auth_checklist_integrity
"""

from __future__ import annotations

import tempfile
import textwrap
import unittest
from pathlib import Path

from tools.phase_a.check_auth_checklist_integrity import (
    check_auth_checklist,
    extract_round_date,
    render_round_template,
    validate_latest_round_date,
)


def _write_temp_markdown(markdown: str) -> Path:
    temp_dir = Path(tempfile.mkdtemp(prefix="auth_checklist_test_"))
    path = temp_dir / "AUTH_IMPLEMENTATION_CHECKLIST.md"
    path.write_text(markdown, encoding="utf-8")
    return path


class CheckAuthChecklistIntegrityTests(unittest.TestCase):
    def test_extract_round_date_reads_valid_prefix(self) -> None:
        self.assertEqual(extract_round_date("2026-04-13, validator pass"), "2026-04-13")

    def test_extract_round_date_returns_none_without_prefix(self) -> None:
        self.assertIsNone(extract_round_date("validator pass without date"))

    def test_render_round_template_contains_required_sections(self) -> None:
        template = render_round_template("2026-04-13", "template coverage pass")
        self.assertIn("## Round signal updates (2026-04-13, template coverage pass)", template)
        self.assertIn("| unstarted |", template)
        self.assertIn("| in_progress |", template)
        self.assertIn("| finished |", template)
        self.assertIn("## Round non-breakage proof checklist (2026-04-13, template coverage pass)", template)

    def test_render_round_template_supports_empty_label(self) -> None:
        template = render_round_template("2026-04-13", "")
        self.assertIn("## Round signal updates (2026-04-13)", template)
        self.assertIn("## Round non-breakage proof checklist (2026-04-13)", template)

    def test_valid_latest_round_passes(self) -> None:
        markdown = textwrap.dedent(
            """
            # Auth Implementation Checklist

            ## Round signal updates (2026-04-13, sample pass)

            | Signal | Items updated this round | Evidence |
            |---|---|---|
            | unstarted | pending redis adapter | none |
            | in_progress | middleware wiring | tests in progress |
            | finished | parser normalization | tests landed |

            ## Round non-breakage proof checklist (2026-04-13, sample pass)

            - [x] Added regression tests.
            - [x] Preserved payload contract.
            """
        ).strip()
        path = _write_temp_markdown(markdown)

        report = check_auth_checklist(path, scope="latest")

        self.assertTrue(report.valid)
        self.assertEqual(len(report.violations), 0)

    def test_missing_signal_state_fails(self) -> None:
        markdown = textwrap.dedent(
            """
            # Auth Implementation Checklist

            ## Round signal updates (2026-04-13, missing finished)

            | Signal | Items updated this round | Evidence |
            |---|---|---|
            | unstarted | pending redis adapter | none |
            | in_progress | middleware wiring | tests in progress |

            ## Round non-breakage proof checklist (2026-04-13, missing finished)

            - [x] Added regression tests.
            """
        ).strip()
        path = _write_temp_markdown(markdown)

        report = check_auth_checklist(path, scope="latest")

        self.assertFalse(report.valid)
        kinds = {v.kind for v in report.violations}
        self.assertIn("missing_signal_states", kinds)

    def test_unexpected_signal_state_fails(self) -> None:
        markdown = textwrap.dedent(
            """
            # Auth Implementation Checklist

            ## Round signal updates (2026-04-13, unexpected state)

            | Signal | Items updated this round | Evidence |
            |---|---|---|
            | unstarted | pending redis adapter | none |
            | in_progress | middleware wiring | tests in progress |
            | finished | parser normalization | tests landed |
            | blocked | dependency outage | waiting |

            ## Round non-breakage proof checklist (2026-04-13, unexpected state)

            - [x] Added regression tests.
            """
        ).strip()
        path = _write_temp_markdown(markdown)

        report = check_auth_checklist(path, scope="latest")

        self.assertFalse(report.valid)
        kinds = {v.kind for v in report.violations}
        self.assertIn("unexpected_signal_states", kinds)

    def test_missing_proof_checklist_for_latest_fails(self) -> None:
        markdown = textwrap.dedent(
            """
            # Auth Implementation Checklist

            ## Round signal updates (2026-04-12, older round)

            | Signal | Items updated this round | Evidence |
            |---|---|---|
            | unstarted | pending redis adapter | none |
            | in_progress | middleware wiring | tests in progress |
            | finished | parser normalization | tests landed |

            ## Round non-breakage proof checklist (2026-04-12, older round)

            - [x] Added regression tests.

            ## Round signal updates (2026-04-13, latest without proof)

            | Signal | Items updated this round | Evidence |
            |---|---|---|
            | unstarted | pending redis adapter | none |
            | in_progress | middleware wiring | tests in progress |
            | finished | parser normalization | tests landed |
            """
        ).strip()
        path = _write_temp_markdown(markdown)

        report = check_auth_checklist(path, scope="latest")

        self.assertFalse(report.valid)
        kinds = {v.kind for v in report.violations}
        self.assertIn("missing_round_proof_checklist", kinds)

    def test_empty_proof_checklist_fails(self) -> None:
        markdown = textwrap.dedent(
            """
            # Auth Implementation Checklist

            ## Round signal updates (2026-04-13, empty proof)

            | Signal | Items updated this round | Evidence |
            |---|---|---|
            | unstarted | pending redis adapter | none |
            | in_progress | middleware wiring | tests in progress |
            | finished | parser normalization | tests landed |

            ## Round non-breakage proof checklist (2026-04-13, empty proof)
            """
        ).strip()
        path = _write_temp_markdown(markdown)

        report = check_auth_checklist(path, scope="latest")

        self.assertFalse(report.valid)
        kinds = {v.kind for v in report.violations}
        self.assertIn("empty_proof_checklist", kinds)

    def test_unchecked_proof_checklist_fails(self) -> None:
        markdown = textwrap.dedent(
            """
            # Auth Implementation Checklist

            ## Round signal updates (2026-04-13, unchecked proof)

            | Signal | Items updated this round | Evidence |
            |---|---|---|
            | unstarted | pending redis adapter | none |
            | in_progress | middleware wiring | tests in progress |
            | finished | parser normalization | tests landed |

            ## Round non-breakage proof checklist (2026-04-13, unchecked proof)

            - [ ] Added regression tests.
            - [ ] Preserved payload contract.
            """
        ).strip()
        path = _write_temp_markdown(markdown)

        report = check_auth_checklist(path, scope="latest")

        self.assertFalse(report.valid)
        kinds = {v.kind for v in report.violations}
        self.assertIn("unchecked_proof_checklist", kinds)

    def test_scope_all_detects_orphans(self) -> None:
        markdown = textwrap.dedent(
            """
            # Auth Implementation Checklist

            ## Round signal updates (2026-04-12, round one)

            | Signal | Items updated this round | Evidence |
            |---|---|---|
            | unstarted | pending redis adapter | none |
            | in_progress | middleware wiring | tests in progress |
            | finished | parser normalization | tests landed |

            ## Round non-breakage proof checklist (2026-04-12, round one)

            - [x] Added regression tests.

            ## Round non-breakage proof checklist (2026-04-13, orphan proof)

            - [x] Orphan item.
            """
        ).strip()
        path = _write_temp_markdown(markdown)

        report = check_auth_checklist(path, scope="all")

        self.assertFalse(report.valid)
        kinds = {v.kind for v in report.violations}
        self.assertIn("orphan_proof_checklist", kinds)

    def test_scope_latest_ignores_historical_orphans(self) -> None:
        markdown = textwrap.dedent(
            """
            # Auth Implementation Checklist

            ## Round signal updates (2026-04-12, historical signal)

            | Signal | Items updated this round | Evidence |
            |---|---|---|
            | unstarted | pending redis adapter | none |
            | in_progress | middleware wiring | tests in progress |
            | finished | parser normalization | tests landed |

            ## Round non-breakage proof checklist (2026-04-12, historical signal)

            - [x] Added regression tests.

            ## Round non-breakage proof checklist (2026-04-11, orphan proof)

            - [x] Legacy orphan section.

            ## Round signal updates (2026-04-13, latest valid round)

            | Signal | Items updated this round | Evidence |
            |---|---|---|
            | unstarted | pending redis adapter | none |
            | in_progress | middleware wiring | tests in progress |
            | finished | parser normalization | tests landed |

            ## Round non-breakage proof checklist (2026-04-13, latest valid round)

            - [x] Added regression tests.
            """
        ).strip()
        path = _write_temp_markdown(markdown)

        report = check_auth_checklist(path, scope="latest")

        self.assertTrue(report.valid)
        self.assertEqual(len(report.violations), 0)

    def test_validate_latest_round_date_passes_when_matching(self) -> None:
        markdown = textwrap.dedent(
            """
            # Auth Implementation Checklist

            ## Round signal updates (2026-04-13, date match)

            | Signal | Items updated this round | Evidence |
            |---|---|---|
            | unstarted | pending redis adapter | none |
            | in_progress | middleware wiring | tests in progress |
            | finished | parser normalization | tests landed |

            ## Round non-breakage proof checklist (2026-04-13, date match)

            - [x] Added regression tests.
            """
        ).strip()
        path = _write_temp_markdown(markdown)
        report = check_auth_checklist(path, scope="latest")
        violations = validate_latest_round_date(report, "2026-04-13")
        self.assertEqual(violations, [])

    def test_validate_latest_round_date_fails_when_mismatch(self) -> None:
        markdown = textwrap.dedent(
            """
            # Auth Implementation Checklist

            ## Round signal updates (2026-04-12, date mismatch)

            | Signal | Items updated this round | Evidence |
            |---|---|---|
            | unstarted | pending redis adapter | none |
            | in_progress | middleware wiring | tests in progress |
            | finished | parser normalization | tests landed |

            ## Round non-breakage proof checklist (2026-04-12, date mismatch)

            - [x] Added regression tests.
            """
        ).strip()
        path = _write_temp_markdown(markdown)
        report = check_auth_checklist(path, scope="latest")
        violations = validate_latest_round_date(report, "2026-04-13")
        self.assertEqual(len(violations), 1)
        self.assertEqual(violations[0].kind, "latest_round_date_mismatch")


if __name__ == "__main__":
    unittest.main()
