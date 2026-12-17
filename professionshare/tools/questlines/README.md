# Quest line scraper

Builds the data of ProfessionShare's "Quests" tab from Wowhead guides. Dev tool, not shipped.
How to run it, add a line and read the report: `professionshare/.claude/skills/update-quest-lines/SKILL.md`.

```
python -m unittest discover -s tests     # offline tests
python scrape.py guide [--key KEY]       # fetch (cached) + parse -> out/<key>.guide.json, out/<key>.report.md
python scrape.py quests [--key KEY]      # quest + item pages (cached) -> out/<key>.quests.json; exit 2 = bot challenge
```
