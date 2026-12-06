import unittest

from install_profile import merge_settings


class MigrationTest(unittest.TestCase):
    def test_keeps_local_overrides_and_new_defaults(self):
        old = {"same": 0, "changed": {"choice": 1, "default": 1}, "remap": [1, 2], "use_gesture_detection": True}
        user = {"same": 0, "changed": {"choice": 2, "default": 1}, "remap": [3, 4], "use_gesture_detection": False}
        new = {"same": 1, "changed": {"choice": 1, "default": 7}, "remap": [3], "natural_casting_enabled": True}
        self.assertEqual(
            merge_settings(old,user,new),
            {"same": 1, "changed": {"choice": 2, "default": 7}, "remap": [3, 4], "natural_casting_enabled": True},
        )

    def test_migration_preserves_unknown_local_keys_but_drops_removed_defaults(self):
        self.assertEqual(merge_settings(
            {"obsolete": 3}, {"obsolete": 4, "profile_custom": 7}, {}
        ), {"profile_custom": 7})


if __name__ == "__main__":
    unittest.main()
