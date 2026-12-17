"""Offline tests of the guide parser (no network). Run: python -m unittest discover -s tests (from tools/questlines)."""

import json
import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))

import guide  # noqa: E402
import scrape  # noqa: E402
import wowhead  # noqa: E402


def fixture() -> str:
    with open(os.path.join(HERE, "fixtures", "guide.markup"), encoding="utf-8") as handle:
        return handle.read()


class GuideParseTest(unittest.TestCase):
    def setUp(self):
        self.parsed = guide.parse(fixture(), "Dungeon 2", "Set Lists")

    def test_parts_only_with_quest_lists_and_only_in_the_section(self):
        self.assertEqual([p["title"] for p in self.parsed["parts"]], ["Part 1: Wrists", "Part 2: Belt"])
        self.assertNotIn(900, guide.quest_ids(self.parsed))

    def test_faction_pair_gets_the_named_class_and_variants_get_side(self):
        quests = self.parsed["parts"][0]["steps"][0]["quests"]
        self.assertIn({"id": 100, "side": "A", "class": "HUNTER"}, quests)
        self.assertIn({"id": 101, "side": "H", "class": "HUNTER"}, quests)
        self.assertIn({"id": 106, "side": "H", "class": "SHAMAN"}, quests)
        self.assertIn({"id": 103, "side": "A", "class": "PALADIN"}, quests)

    def test_correction_replaces_the_class_quest_of_a_step(self):
        applied = guide.apply_corrections(self.parsed, [{"part": 1, "step": 1, "class": "HUNTER", "side": "A", "id": 777}])
        quests = self.parsed["parts"][0]["steps"][0]["quests"]
        self.assertIn({"id": 777, "side": "A", "class": "HUNTER"}, quests)
        self.assertNotIn({"id": 100, "side": "A", "class": "HUNTER"}, quests)
        self.assertEqual(len(applied), 1)

    def test_correction_for_a_missing_step_raises(self):
        with self.assertRaises(ValueError):
            guide.apply_corrections(self.parsed, [{"part": 9, "step": 1, "class": "HUNTER", "side": "A", "id": 1}])

    def test_box_quests_before_the_quest_list_are_ignored(self):
        self.assertNotIn(999, guide.quest_ids(self.parsed))

    def test_quest_named_in_step_text_is_not_a_step(self):
        self.assertNotIn(299, guide.quest_ids(self.parsed))

    def test_list_step_holds_all_its_quests_and_shared_steps_have_no_limits(self):
        steps = self.parsed["parts"][1]["steps"]
        self.assertEqual(steps[0]["quests"], [{"id": 200}])
        self.assertEqual(steps[1]["quests"], [{"id": 201}, {"id": 202}])
        self.assertEqual(steps[2]["quests"], [{"id": 203, "side": "A"}, {"id": 204, "side": "H"}])

    def test_sets_per_class_without_duplicates(self):
        self.assertEqual(self.parsed["sets"], {"SHAMAN": [300, 301], "MAGE": [310]})

    def test_for_class_picks_the_class_variant_then_the_faction(self):
        steps = guide.for_class(self.parsed, "SHAMAN", "H")
        self.assertEqual([s["quests"] for s in steps], [[106], [200], [201, 202], [204]])
        steps = guide.for_class(self.parsed, "HUNTER", "A")
        self.assertEqual([s["quests"] for s in steps], [[100], [200], [201, 202], [203]])

    def test_problems_flag_a_quest_linked_for_two_classes(self):
        problems = scrape.guide_problems(self.parsed)
        self.assertTrue(any("quest 104" in p for p in problems), problems)

    def test_unknown_section_names_the_headings(self):
        with self.assertRaises(ValueError) as caught:
            guide.section(fixture(), "Dungeon 3")
        self.assertIn("Dungeon 2", str(caught.exception))


class MarkupExtractTest(unittest.TestCase):
    def test_longest_string_block_wins_and_non_string_calls_are_skipped(self):
        body = json.dumps("[h2]Long guide body[/h2] " * 5)
        html = ('<script>WH.markup.printHtml(\n WH.getPageData("x"), "a");</script>'
                f'<script>WH.markup.printHtml("[b]short[/b]", "b");</script>'
                f'<script>WH.markup.printHtml({body}, "c");</script>')
        self.assertTrue(wowhead.guide_markup(html).startswith("[h2]Long guide body"))

    def test_page_without_markup_raises(self):
        with self.assertRaises(ValueError):
            wowhead.guide_markup("<html>blocked</html>")


class SourcesTest(unittest.TestCase):
    def test_shipped_sources_load_with_unique_keys(self):
        lines = scrape.load_sources()
        self.assertTrue(lines)
        for line in lines:
            self.assertTrue(line["key"].replace("_", "").isalnum())
            self.assertTrue(line["url"].startswith("https://www.wowhead.com/"))


if __name__ == "__main__":
    unittest.main()
