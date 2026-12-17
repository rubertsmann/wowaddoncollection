"""Quest and item page parsing, and the fetcher's bot-challenge guard (python -m unittest discover -s tests)."""

import io
import os
import sys
import tempfile
import unittest
from unittest import mock

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))

import quest  # noqa: E402
import scrape  # noqa: E402
import wowhead  # noqa: E402


def fixture(name):
    with open(os.path.join(HERE, "fixtures", name), encoding="utf-8") as handle:
        return handle.read()


class QuestPageTest(unittest.TestCase):
    def test_same_giver_and_ender(self):
        q = quest.parse(fixture("quest_same_ender.html"), 500)
        self.assertEqual(q["giver"], {"npc": 7001, "zone": 440, "x": 52.4, "y": 27.2})
        self.assertIsNone(q["ender"])
        self.assertIsNone(q["side"])
        self.assertEqual(q["zone"], 440)

    def test_needs_skip_provided_and_rewards(self):
        q = quest.parse(fixture("quest_same_ender.html"), 500)
        self.assertEqual(q["need"], [{"item": 9001, "qty": 1}, {"item": 9002, "qty": 25}])
        self.assertEqual(q["money"], 40 * 10000 + 5 * 100)
        self.assertEqual(q["reward"], [9100])

    def test_requires_lists_alternatives(self):
        self.assertEqual(quest.parse(fixture("quest_same_ender.html"), 500)["requires"], [501, 502])

    def test_item_start_and_other_ender(self):
        q = quest.parse(fixture("quest_other_ender.html"), 600)
        self.assertEqual(q["giver"], {"item": 9200})
        self.assertEqual(q["ender"], {"npc": 7002, "zone": 1497, "x": 60.1, "y": 41.8})
        self.assertEqual(q["side"], "H")
        self.assertIsNone(q["zone"])
        self.assertEqual((q["need"], q["money"], q["reward"], q["choice"]), ([], 0, [], [9300, 9301]))
        self.assertEqual(q["requires"], [])

    def test_point_without_map_spot_keeps_zone(self):
        q = quest.parse(fixture("quest_no_spot.html"), 700)
        self.assertEqual(q["giver"], {"npc": 7003, "zone": 139, "x": 81.4, "y": 59.8})
        self.assertEqual(q["ender"], {"npc": 7004, "zone": 2017})

    def test_wrong_id_or_blocked_page_raises(self):
        with self.assertRaises(ValueError):
            quest.parse(fixture("quest_same_ender.html"), 501)
        with self.assertRaises(ValueError):
            quest.parse("", 500)

    def test_item_source_prefers_vendor_over_drop(self):
        self.assertEqual(quest.item_source(fixture("item_page.html")), "v")
        self.assertIsNone(quest.item_source("<html></html>"))

    def test_item_source_created_by_spell_wins(self):
        page = fixture("item_page.html").replace("id: 'comments'", "id: 'comments'}); new Listview({id: 'created-by-spell'")
        self.assertEqual(quest.item_source(page), "c")


class QuestProblemsTest(unittest.TestCase):
    def test_side_mismatch_is_reported(self):
        parsed = {"parts": [{"n": 1, "steps": [{"n": 2, "quests": [{"id": 1, "side": "A"}, {"id": 2, "side": "H"},
                                                                    {"id": 3}]}]}]}
        pages = {1: {"side": "H"}, 2: {"side": "H"}, 3: {"side": "A"}}
        self.assertEqual(scrape.quest_problems(parsed, pages),
                         ["part 1 step 2: quest 1 is A in the guide but H on its page"])


class _Response(io.BytesIO):
    def __init__(self, body, status, headers):
        super().__init__(body)
        self.status, self.headers = status, headers

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False


class FetchGuardTest(unittest.TestCase):
    def setUp(self):
        self.cache = tempfile.mkdtemp()
        self.pace = mock.patch.object(wowhead, "PACE_SECONDS", 0)
        self.pace.start()

    def tearDown(self):
        self.pace.stop()

    def test_challenge_raises_and_caches_nothing(self):
        answer = _Response(b"", 202, {"x-amzn-waf-action": "challenge"})
        with mock.patch("urllib.request.urlopen", return_value=answer):
            with self.assertRaises(wowhead.Blocked):
                wowhead.fetch("https://example.invalid/quest=1", cache_dir=self.cache)
        self.assertEqual(os.listdir(self.cache) if os.path.isdir(self.cache) else [], [])

    def test_real_page_is_cached(self):
        body = ("<html>" + "x" * 6000 + "</html>").encode()
        with mock.patch("urllib.request.urlopen", return_value=_Response(body, 200, {})):
            first = wowhead.fetch("https://example.invalid/quest=2", cache_dir=self.cache)
        with mock.patch("urllib.request.urlopen", side_effect=AssertionError("network used")):
            self.assertEqual(wowhead.fetch("https://example.invalid/quest=2", cache_dir=self.cache), first)

    def test_browser_session_is_used_and_cached(self):
        class FakeBrowser:
            def __init__(self):
                self.asked = []

            def get(self, url, ready):
                self.asked.append(url)
                page = "<html>g_quests[3]" + "x" * 6000
                assert ready(page)
                return page

        fake = FakeBrowser()
        with mock.patch.object(wowhead, "browser", fake), \
                mock.patch("urllib.request.urlopen", side_effect=AssertionError("urllib used")):
            first = wowhead.fetch("https://example.invalid/quest=3", cache_dir=self.cache,
                                  ready=lambda page: "g_quests[3]" in page)
            again = wowhead.fetch("https://example.invalid/quest=3", cache_dir=self.cache)
        self.assertEqual((first, fake.asked), (again, ["https://example.invalid/quest=3"]))


if __name__ == "__main__":
    unittest.main()
