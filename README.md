# wowaddons

World of Warcraft **Forever** addons, one folder per addon. Each folder has its own README, CHANGELOG, tests
(`luajit tests/run.lua`, run inside the folder) and a `tools/pipeline.json` that the shared pipeline in
[`tools/pipeline/`](tools/pipeline/README.md) reads: `build.py` (reproducible release zip), `deploy.py` (copies the addon
into the game), `upload-curseforge.ps1`, and `new_addon.py` (a new addon already set up for all of it).

| Folder | Addon | Latest release (tag) |
|---|---|---|
| [`professionshare/`](professionshare/README.md) | ProfessionShare (until 0.7.3: TalentShare): guild professions, recipes and crafting order board | `talentshare/v0.7.3` (new tags: `professionshare/v*`) |
| [`guildgames/`](guildgames/README.md) | AzeCaught (folder and saved data: GuildGames): catch and raise companions, duels, minigames and guild leaderboards | `guildgames/v0.1.0` |
| [`libguildsync/`](libguildsync/README.md) | LibGuildSync-1.0: shared guild sync library, embedded by ProfessionShare and GuildGames | `libguildsync/minor-1` |
| [`fpvcigarette/`](fpvcigarette/README.md) | FPV Cigarette: first-person cigarette overlay, dancer window | `fpvcigarette/v0.2.0` |
| [`foreverbetteruiplus/`](foreverbetteruiplus/README.md) | ForeverBetterUIPlus | not released yet |
| [`rotationhelperextreme/`](rotationhelperextreme/README.md) | RotationHelperExtreme: Shows the next spell to cast from your own configurable, per-profile rule list | not released yet |

ProfessionShare and GuildGames embed `libguildsync/LibGuildSync` (`embeds` in their `tools/pipeline.json`): `deploy.py` links
it into `Libs/` for the tests (the link is git-ignored), and `build.py` and `deploy.py` copy the real files.

Until 0.7.1 this repository held only TalentShare (its history is kept; the files moved into `talentshare/`, renamed to
`professionshare/` with the addon on 2026-11-21).
Tags of the other addons are prefixed with their folder name.
