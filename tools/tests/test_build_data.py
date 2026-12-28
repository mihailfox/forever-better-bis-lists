"""Offline regression tests for the Wowhead guide parser.

Run with: python -m unittest discover -s tools/tests -v
"""

import sys
import unittest
from pathlib import Path

TOOLS_DIR = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS_DIR))

import build_data  # noqa: E402


class GuideRegistryTests(unittest.TestCase):
    def test_guide_registry_has_29_unique_builds_across_nine_classes(self):
        keys = [f"{guide[0].lower()}-{guide[1]}" for guide in build_data.GUIDES]
        classes = {guide[0] for guide in build_data.GUIDES}

        self.assertEqual(len(keys), 29)
        self.assertEqual(len(keys), len(set(keys)))
        self.assertEqual(
            classes,
            {
                "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST",
                "SHAMAN", "MAGE", "WARLOCK", "DRUID",
            },
        )

    def test_survival_hunter_builds_are_separate(self):
        hunter_keys = {
            f"{guide[0].lower()}-{guide[1]}"
            for guide in build_data.GUIDES
            if guide[0] == "HUNTER"
        }

        self.assertIn("hunter-survival-weaving", hunter_keys)
        self.assertIn("hunter-survival-melee", hunter_keys)


class SlotParsingTests(unittest.TestCase):
    def test_common_armor_slots_map_to_inventory_ids(self):
        cases = {
            "Head": ("Head", [1]),
            "Neck": ("Neck", [2]),
            "Shoulders": ("Shoulders", [3]),
            "Back": ("Back", [15]),
            "Chest": ("Chest", [5]),
            "Wrists": ("Wrists", [9]),
            "Hands": ("Hands", [10]),
            "Waist": ("Waist", [6]),
            "Legs": ("Legs", [7]),
            "Feet": ("Feet", [8]),
            "Rings": ("Rings", [11, 12]),
            "Trinkets": ("Trinkets", [13, 14]),
        }

        for heading, expected in cases.items():
            with self.subTest(heading=heading):
                self.assertEqual(build_data.slot_of(heading, "WARRIOR"), expected)

    def test_weapon_heading_precedence_is_preserved(self):
        self.assertEqual(
            build_data.slot_of("Non-Dagger Main-Hand", "ROGUE"),
            ("Main Hand (no dagger)", [16]),
        )
        self.assertEqual(
            build_data.slot_of("Dagger Main-Hand", "ROGUE"),
            ("Main Hand (dagger)", [16]),
        )
        self.assertEqual(
            build_data.slot_of("Off-Hand", "PALADIN"),
            ("Off Hand", [17]),
        )

    def test_shaman_idol_heading_is_normalized_to_totem(self):
        self.assertEqual(build_data.slot_of("Idol", "SHAMAN"), ("Totem", [18]))
        self.assertEqual(build_data.slot_of("Idol", "DRUID"), ("Idol", [18]))


class ItemParsingTests(unittest.TestCase):
    def test_item_faction_markers_and_notes_are_assigned_to_the_right_item(self):
        raw = (
            "[item=100][img=icons/alliance.png] +5 Hit[br]"
            "[item=200][img=icons/horde.png] +6 Hit"
        )

        self.assertEqual(
            build_data.parse_items(raw),
            [(100, "A", "+5 Hit"), (200, "H", "+6 Hit")],
        )

    def test_leading_faction_marker_applies_to_the_following_item(self):
        raw = "[img=icons/horde.png][item=300]"

        self.assertEqual(build_data.parse_items(raw), [(300, "H", "")])

    def test_rank_small_print_is_preserved(self):
        self.assertEqual(
            build_data.rank_text("BiS[small]Raid BiS[/small]"),
            "BiS (Raid BiS)",
        )

    def test_rank_icon_is_translated_to_build_name(self):
        self.assertEqual(
            build_data.rank_text(
                "BiS[small][icon name=spell_shadow_shadowbolt][/icon][/small]"
            ),
            "BiS (Shadow)",
        )

    def test_source_parser_keeps_entity_and_faction_ids(self):
        parsed = build_data.parse_source("[npc=12345][faction=54321]")
        self.assertEqual(len(parsed), 1)
        self.assertIn("[npc=12345]", parsed[0]["raw"])
        self.assertEqual(parsed[0]["factions"], ["54321"])

    def test_table_parser_preserves_rank_items_and_source(self):
        table = """
        [table]
        [tr][td]Rank[/td][td]Item[/td][td]Source[/td][/tr]
        [tr][td]BiS[small]Raid BiS[/small][/td][td][item=100][/td][td][npc=123][/td][/tr]
        [/table]
        """

        rows = build_data.table_rows(table)

        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0]["rank"], "BiS (Raid BiS)")
        self.assertEqual(rows[0]["items"], [(100, "", "")])
        self.assertEqual(rows[0]["src"][0]["raw"], "[npc=123]")


if __name__ == "__main__":
    unittest.main()
