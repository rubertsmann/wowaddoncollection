"""Offline tests of the dataset writer and its checks (no network)."""

import os
import shutil
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))

import dataset  # noqa: E402


def sample_guide() -> dict:
    return {
        "key": "sample_line",
        "title": {"enUS": 'Sample "line"', "deDE": "Beispielreihe"},
        "parts": [
            {"n": 1, "steps": [
                {"n": 1, "quests": [{"id": 10, "side": "A", "class": "SHAMAN"}, {"id": 11, "side": "H", "class": "SHAMAN"},
                                    {"id": 12, "side": "H", "class": "MAGE"}]},
                {"n": 2, "quests": [{"id": 20}]},
            ]},
            {"n": 2, "steps": [{"n": 1, "quests": [{"id": 30, "side": "H"}, {"id": 31}, {"id": 32}, {"id": 33}, {"id": 34}]}]},
        ],
        "sets": {"SHAMAN": [500, 501], "MAGE": [600]},
    }


def sample_quests() -> dict:
    return {
        "key": "sample_line",
        "quests": {
            "11": {"side": "H", "giver": {"npc": 1, "zone": 440, "x": 52.4, "y": 27.2}, "ender": None,
                   "need": [{"item": 16006, "qty": 1}], "money": 0, "reward": [], "choice": [], "requires": []},
            "12": {"side": "H", "giver": {"npc": 1, "zone": 440, "x": 52.4, "y": 27.2}, "ender": None,
                   "need": [], "money": 0, "reward": [], "choice": [], "requires": []},
            "20": {"side": None, "giver": {"item": 9200}, "ender": {"npc": 2, "zone": 2017},
                   "need": [{"item": 13423, "qty": 10}, {"item": 22338, "qty": 25}], "money": 400000,
                   "reward": [22320], "choice": [], "requires": [11, 999]},
            "30": {"side": "H", "zone": None, "giver": {"npc": 3}, "ender": None, "need": [], "money": 0, "reward": [],
                   "choice": [901, 902], "requires": [31]},
            "32": {"side": None, "giver": None, "ender": {"npc": 5, "zone": 1537}, "need": [], "money": 0,
                   "reward": [], "choice": [], "requires": []},
            "34": {"side": None, "zone": 139, "giver": {"npc": 6}, "ender": None, "need": [], "money": 0,
                   "reward": [], "choice": [], "requires": []},
            "33": {"side": None, "giver": None, "ender": None, "need": [], "money": 0, "reward": [], "choice": [],
                   "requires": []},
            "31": {"side": None, "giver": {"object": 4, "zone": 139, "x": 81.4, "y": 59.8}, "ender": None,
                   "need": [{"item": 12810, "qty": 2}], "money": 0, "reward": [], "choice": [], "requires": []},
        },
        "sources": {"16006": "c", "13423": "d", "22338": None, "12810": "v"},
        "problems": [],
    }


def by_id(quests_json: dict) -> dict:
    return {int(k): v for k, v in quests_json["quests"].items()}


class ChecksTest(unittest.TestCase):
    def test_requiring_a_quest_of_the_same_or_a_later_step_is_reported(self):
        problems = dataset.chain_problems(sample_guide(), by_id(sample_quests()))
        self.assertEqual(problems, ["quest 30 (step 2.1) requires quest 31 (step 2.1): guide order is wrong"])

    def test_missing_page_and_giver_without_zone_are_reported(self):
        problems = dataset.location_problems(sample_guide(), by_id(sample_quests()))
        self.assertEqual(problems, ["quest 10: no quest page data",
                                    "quest 30: no zone for its giver, its ender or the quest",
                                    "quest 33: no zone for its giver, its ender or the quest"])

    def test_quest_zone_places_a_giver_without_a_map_spot(self):
        text = dataset.to_lua([(sample_guide(), sample_quests())])
        self.assertIn("[34] = { zone = 139, giver = { npc = 6 } },", text)

    def test_quest_without_giver_is_written_without_one(self):
        text = dataset.to_lua([(sample_guide(), sample_quests())])
        self.assertIn("[32] = { ender = { npc = 5, zone = 1537 } },", text)

    def test_item_giver_needs_no_zone(self):
        problems = dataset.location_problems(sample_guide(), by_id(sample_quests()))
        self.assertFalse([p for p in problems if p.startswith("quest 20")])

    def test_class_quest_rewarding_another_class_set_is_reported(self):
        quests = by_id(sample_quests())
        quests[11]["reward"] = [600]
        self.assertEqual(dataset.reward_set_problems(sample_guide(), quests),
                         ["part 1 step 1: quest 11 is linked for SHAMAN/H but rewards MAGE set items "
                          "(add a correction to sources.json)"])
        quests[11]["reward"] = [500]
        self.assertEqual(dataset.reward_set_problems(sample_guide(), quests), [])

    def test_prerequisite_outside_the_line_is_a_note(self):
        self.assertEqual(dataset.outside_requires(sample_guide(), by_id(sample_quests())),
                         ["quest 20 requires quest 999, which is not in the line"])

    def test_class_view_takes_the_class_quest_and_its_needs(self):
        view = dataset.class_view(sample_guide(), by_id(sample_quests()), "SHAMAN", "H")
        self.assertEqual([step["quests"] for step in view], [[11], [20], [30, 31, 32, 33, 34]])
        self.assertEqual(view[1]["need"], [(13423, 10), (22338, 25)])


class LuaTest(unittest.TestCase):
    def setUp(self):
        self.text = dataset.to_lua([(sample_guide(), sample_quests())])

    def test_output_is_stable(self):
        self.assertEqual(self.text, dataset.to_lua([(sample_guide(), sample_quests())]))

    def test_quests_and_sources_sorted_and_unknown_source_left_out(self):
        self.assertLess(self.text.index("[11] ="), self.text.index("[20] ="))
        self.assertLess(self.text.index("[12810] ="), self.text.index("[16006] ="))
        self.assertNotIn("[22338] =", self.text)

    def test_shapes(self):
        self.assertIn('{ key = "sample_line", title = { deDE = "Beispielreihe", enUS = "Sample \\"line\\"" }, parts = {', self.text)

    def test_a_line_without_english_title_is_refused(self):
        guide = sample_guide()
        guide["title"] = {"deDE": "nur deutsch"}
        with self.assertRaises(ValueError):
            dataset.to_lua([(guide, sample_quests())])
        self.assertIn('{ id = 11, side = "H", class = "SHAMAN" }', self.text)
        self.assertIn("[20] = { giver = { item = 9200 }, ender = { npc = 2, zone = 2017 }, "
                      "need = { { 13423, 10 }, { 22338, 25 } }, money = 400000, reward = { 22320 } },", self.text)
        self.assertIn("choice = { 901, 902 }", self.text)
        self.assertIn("SHAMAN = { 500, 501 },", self.text)

    @unittest.skipUnless(shutil.which("luajit"), "luajit not on PATH")
    def test_loads_in_lua(self):
        with tempfile.TemporaryDirectory() as folder:
            path = os.path.join(folder, "QuestLineDataset.lua")
            with open(path, "w", encoding="utf-8") as handle:
                handle.write(self.text)
            check = ("local addon = {} ; assert(loadfile(%r))('ProfessionShare', addon) ; " % path.replace("\\", "/") +
                     "local d = addon.QuestLineDataset ; "
                     "assert(d.lines[1].parts[1].steps[1].quests[2].id == 11) ; "
                     "assert(d.quests[20].need[2][2] == 25 and d.quests[31].giver.x == 81.4) ; "
                     "assert(d.sources[16006] == 'c') ; print('ok')")
            result = subprocess.run(["luajit", "-e", check], capture_output=True, text=True)
            self.assertEqual(result.stdout.strip(), "ok", result.stderr)


if __name__ == "__main__":
    unittest.main()
