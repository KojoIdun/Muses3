import pathlib
import tempfile
import unittest

from tools.observability.check_phase_closure_invariants import (
    Invariant,
    evaluate_invariant,
    find_forbidden_hits,
    find_missing_snippets,
    find_order_violations,
    main,
)


class PhaseClosureInvariantTests(unittest.TestCase):
    def test_find_missing_snippets(self) -> None:
        text = "alpha beta gamma"
        missing = find_missing_snippets(text, ("alpha", "delta"))
        self.assertEqual(missing, ["delta"])

    def test_find_order_violations(self) -> None:
        text = "third first second"
        violations = find_order_violations(text, (("first", "second"), ("second", "third")))
        self.assertEqual(len(violations), 1)
        self.assertIn("second", violations[0])

    def test_find_forbidden_hits(self) -> None:
        text = "contains this and that"
        hits = find_forbidden_hits(text, ("that", "missing"))
        self.assertEqual(hits, ["that"])

    def test_evaluate_invariant_reports_errors(self) -> None:
        with tempfile.TemporaryDirectory() as tmp_dir:
            root = pathlib.Path(tmp_dir)
            target = root / "sample.swift"
            target.write_text("let one = 1\n", encoding="utf-8")

            invariant = Invariant(
                id="test.invariant",
                file_path="sample.swift",
                required_snippets=("let one", "let two"),
                ordered_snippets=(("let two", "let one"),),
                forbidden_snippets=("let one",),
            )

            errors = evaluate_invariant(root, invariant)
            self.assertEqual(len(errors), 2)
            self.assertTrue(any("missing required snippet" in error for error in errors))
            self.assertTrue(any("forbidden snippet" in error for error in errors))

    def test_main_passes_against_repo(self) -> None:
        exit_code = main([])
        self.assertEqual(exit_code, 0)


if __name__ == "__main__":
    unittest.main()
