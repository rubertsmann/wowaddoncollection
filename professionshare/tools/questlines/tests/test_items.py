"""Item and spell page parsing into item sources, and the Lua the dataset tool reads (python -m unittest discover -s tests)."""

import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))

import items  # noqa: E402


def fixture(name):
    with open(os.path.join(HERE, "fixtures", name), encoding="utf-8") as handle:
        return handle.read()


class ItemPageTest(unittest.TestCase):
    def test_drops_sorted_by_chance_with_zone_and_no_names(self):
        sources = items.item_sources(fixture("item_sources.html"))
        self.assertEqual(sources["d"], [[7001, 2057, 10.9], [7002, 0, 1.5], [7003, 0, 0.0]])
        self.assertNotIn("w", sources)

    def test_vendors_quests_spells_first_list_of_a_tab_wins(self):
        sources = items.item_sources(fixture("item_sources.html"))
        self.assertEqual(sources["v"], [[3004, 1637], [3005, 1519]])
        self.assertEqual(sources["q"], [77])
        self.assertEqual(sources["c"], [3915])

    def test_many_creatures_make_a_world_drop(self):
        rows = ",".join(f'{{"id":{1000 + n},"location":[1],"count":1,"outof":100}}' for n in range(items.WORLD_DROP_NPCS + 1))
        html = "new Listview({\n    id: 'dropped-by',\n        data: [" + rows + "]\n});"
        self.assertEqual(items.item_sources(html), {"w": True})

    def test_page_without_lists(self):
        self.assertEqual(items.item_sources("<html></html>"), {})
        self.assertEqual(items.item_sources("new Listview({ id: 'dropped-by', data: [{broken"), {})


class SpellPageTest(unittest.TestCase):
    def test_trainers_and_recipe_items(self):
        self.assertEqual(items.spell_sources(fixture("spell_sources.html")), {"t": [[1102, 1637], [1103, 1519]], "i": [4345]})


class OutputTest(unittest.TestCase):
    def test_read_list(self):
        self.assertEqual(items.read_list("item 5\nspell 7\nitem x\n\nitem 6\nother 9\n"), ([5, 6], [7]))

    def test_to_lua_is_sorted_and_drops_empty_entries(self):
        text = items.to_lua({9: {"d": [[1, 2, 10.5]], "w": True}, 3: {}, 4: {"q": [7]}}, {8: {"t": [[1, 2]]}, 2: {}})
        self.assertIn("[4] = { q = { 7 } },\n        [9] = { d = { { 1, 2, 10.5 } }, w = true },", text)
        self.assertNotIn("[3]", text)
        self.assertNotIn("[2]", text)
        self.assertTrue(text.startswith("-- generated") and "return {" in text)


if __name__ == "__main__":
    unittest.main()
