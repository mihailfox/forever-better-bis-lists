"""Offline regression tests for the Wowhead guide parser.

Run with: python -m unittest discover -s tools/tests -v
"""

import io
import sys
import unittest
import urllib.error
from pathlib import Path
from unittest.mock import patch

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


    def test_generated_slot_definitions_match_wowhead_slot_order_and_inventory_ids(self):
        labels = [label for _, label, _ in build_data.SLOT_DEFINITIONS]
        keys = [key for key, _, _ in build_data.SLOT_DEFINITIONS]
        self.assertEqual(labels, build_data.ORDER)
        self.assertEqual(len(keys), len(set(keys)))
        definitions = {key: inv for key, _, inv in build_data.SLOT_DEFINITIONS}
        self.assertEqual(definitions["rings"], [11, 12])
        self.assertEqual(definitions["trinkets"], [13, 14])
        self.assertEqual(definitions["off_hand"], [17])
        self.assertEqual(definitions["totem"], [18])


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


class MetadataCacheTests(unittest.TestCase):
    def test_recent_successful_metadata_is_reused(self):
        with patch.dict(
            build_data.NAMES,
            {"item:100": {"n": "Test Item", "q": 4, "i": "inv_sword_04", "lv": 60}},
            clear=True,
        ), patch.dict(
            build_data.NAMES_FETCHED_AT, {"item:100": 950}, clear=True
        ), patch.object(build_data, "FORCE_REFRESH", False):
            self.assertFalse(build_data.needs_lookup("item", 100, now=1000))

    def test_expired_metadata_is_refetched(self):
        expired_at = 1000 - build_data.CACHE_TTL_SECONDS - 1
        with patch.dict(
            build_data.NAMES,
            {"npc:200": {"n": "Test NPC", "q": None, "i": None}},
            clear=True,
        ), patch.dict(
            build_data.NAMES_FETCHED_AT, {"npc:200": expired_at}, clear=True
        ), patch.object(build_data, "FORCE_REFRESH", False):
            self.assertTrue(build_data.needs_lookup("npc", 200, now=1000))

    def test_missing_and_failed_lookups_are_not_considered_cached(self):
        with patch.dict(build_data.NAMES, {"npc:300": None}, clear=True), patch.dict(
            build_data.NAMES_FETCHED_AT, {}, clear=True
        ), patch.object(build_data, "FORCE_REFRESH", False):
            self.assertTrue(build_data.needs_lookup("npc", 300, now=1000))
            self.assertTrue(build_data.needs_lookup("npc", 301, now=1000))

    def test_item_without_item_level_is_refetched_even_when_recent(self):
        with patch.dict(
            build_data.NAMES,
            {"item:400": {"n": "Old Cache Entry", "q": 3, "i": "inv_helmet_01"}},
            clear=True,
        ), patch.dict(
            build_data.NAMES_FETCHED_AT, {"item:400": 999}, clear=True
        ), patch.object(build_data, "FORCE_REFRESH", False):
            self.assertTrue(build_data.needs_lookup("item", 400, now=1000))

    def test_force_refresh_bypasses_fresh_cache(self):
        with patch.dict(
            build_data.NAMES,
            {"item:500": {"n": "Cached Item", "q": 4, "i": "inv_sword_04", "lv": 60}},
            clear=True,
        ), patch.dict(
            build_data.NAMES_FETCHED_AT, {"item:500": 999}, clear=True
        ), patch.object(build_data, "FORCE_REFRESH", True):
            self.assertTrue(build_data.needs_lookup("item", 500, now=1000))

    def test_failed_refresh_keeps_previous_data_but_remains_expired(self):
        previous = {"n": "Known NPC", "q": None, "i": None}
        with patch.dict(build_data.NAMES, {"npc:600": previous}, clear=True), patch.dict(
            build_data.NAMES_FETCHED_AT,
            {"npc:600": 1000 - build_data.CACHE_TTL_SECONDS - 10},
            clear=True,
        ), patch.object(build_data, "FORCE_REFRESH", False), patch.object(
            build_data, "fetch", side_effect=urllib.error.URLError("temporary outage")
        ):
            self.assertEqual(build_data.lookup("npc", 600), previous)
            self.assertTrue(build_data.needs_lookup("npc", 600, now=1000))

    def test_fetch_retries_a_transient_connection_error(self):
        with patch(
            "build_data.urllib.request.urlopen",
            side_effect=[urllib.error.URLError("temporary outage"), io.BytesIO(b"ok")],
        ) as urlopen, patch("build_data.time.sleep"):
            self.assertEqual(build_data.fetch("https://example.test/guide"), "ok")
            self.assertEqual(urlopen.call_count, 2)


class GeneratedBuildDateTests(unittest.TestCase):
    def test_build_date_is_preserved_when_generated_content_is_identical(self):
        existing = (
            'local _, ns = ...\n'
            'ns.data = {\n'
            '  built = "2026-12-01",\n'
            '  items = {},\n'
            '}\n'
        )
        generated = existing.replace("2026-12-01", "2026-12-08")

        self.assertEqual(
            build_data.preserve_build_date_if_unchanged(generated, existing),
            existing,
        )

    def test_build_date_advances_when_generated_data_changes(self):
        existing = (
            'local _, ns = ...\n'
            'ns.data = {\n'
            '  built = "2026-12-01",\n'
            '  items = {},\n'
            '}\n'
        )
        generated = (
            'local _, ns = ...\n'
            'ns.data = {\n'
            '  built = "2026-12-08",\n'
            '  items = { [100] = { n = "New Item" } },\n'
            '}\n'
        )

        self.assertEqual(
            build_data.preserve_build_date_if_unchanged(generated, existing),
            generated,
        )


if __name__ == "__main__":
    unittest.main()
