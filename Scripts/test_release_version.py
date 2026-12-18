import tempfile
from pathlib import Path
import unittest

from release_version import bump, check_tag, next_version, read_config


class ReleaseVersionTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.config = Path(self.directory.name) / "Version.xcconfig"
        self.original = "// Keep this comment\nMARKETING_VERSION = 1.2.3\nCURRENT_PROJECT_VERSION = 42\n"
        self.config.write_text(self.original)

    def test_tag_matches_source(self):
        self.assertEqual(check_tag(self.config, "v1.2.3"), ("1.2.3", "42"))

    def test_invalid_tags_fail_without_writing(self):
        for tag in ["1.2.3", "v1.2.4", "v1.2.3-beta", "v01.2.3"]:
            with self.assertRaises(ValueError):
                check_tag(self.config, tag)
        self.assertEqual(self.config.read_text(), self.original)

    def test_patch_and_build_increase(self):
        self.assertTrue(bump(self.config, "1.2.3", "42"))
        self.assertEqual(read_config(self.config), ("1.2.4", "43"))
        self.assertTrue(self.config.read_text().startswith("// Keep this comment\n"))

    def test_retry_is_idempotent(self):
        bump(self.config, "1.2.3", "42")
        self.assertFalse(bump(self.config, "1.2.3", "42"))
        self.assertEqual(read_config(self.config), ("1.2.4", "43"))

    def test_branch_conflict_is_not_overwritten(self):
        with self.assertRaises(ValueError):
            bump(self.config, "1.2.2", "40")
        self.assertEqual(self.config.read_text(), self.original)

    def test_bad_values_are_rejected(self):
        for version, build in [("1.2", "42"), ("01.2.3", "42"), ("1.2.3", "0"),
                               ("1.2.3", "-1"), ("1.2.3", "4.2"), ("1.2.3", "999999999")]:
            with self.assertRaises(ValueError):
                next_version(version, build)

    def test_missing_and_duplicate_keys_are_rejected(self):
        for text in ["MARKETING_VERSION = 1.2.3\n", self.original + "CURRENT_PROJECT_VERSION = 43\n"]:
            self.config.write_text(text)
            with self.assertRaises(ValueError):
                read_config(self.config)


if __name__ == "__main__":
    unittest.main()