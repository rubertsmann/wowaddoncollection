# B020 Left click on a player in the guild roster shows Lua errors

- Status: reported
- Severity: S1
- Reported: 2026-12-11
- Found in: live, version unknown (2.8.x likely)
- Fixed in: -
- Links: [log](log.md)

## Report
- Who saw it: a guild member (told the developer; developer relays it)
- Build / version: live, exact version unknown
- Where: "the guild tab", most likely the game's own guild roster (ProfessionShare has no Guild tab: its tabs are Recipes, Orders, Mail, Misc Items, Feedback, Debug). Could also be the Guild chat tab. Zone and combat unknown
- What happened (as relayed): left click on players in the guild tab gives a BugSplat / Lua errors; says the logs were sent through the in-game Feedback tab
- Expected: clicking a guild member does nothing ProfessionShare-related and shows no error
- How often: unknown (sounds like every click)

## Reproduction
- Steps: not reproduced yet
- Offline repro: none yet

## Hypotheses (not shown yet)
- H1 (most likely): another addon or the game client itself, not ProfessionShare. ProfessionShare hooks nothing in the guild roster (no Communities/GuildFrame/UnitPopup/menu hook), writes no globals (luajit -bl over every .toc file: 0 GSET), and every game event handler runs through `Log.Protected` (`Core/Game/Events.lua:605-610`), so an error of ours goes to the ProfessionShare log, not a Lua error popup. A BugSplat is a client crash, which addon Lua normally cannot cause.
- H2: the only ProfessionShare path a roster click can reach is `GUILD_ROSTER_UPDATE` (`Core/Game/Events.lua:274`) -> `Channel.PruneRoster` (`Libs/LibGuildSync/Channel.lua:528`) -> `Store.Prune` (`Core/Data/Store.lua:577`). Cheap and protected; would show as an ERROR line `events.game` in the log.
- H3: if "guild tab" means Guild chat: the chat link hover hook (`Core/Game/Drops.lua:259-267`) returns early for anything but an item link; the modified-click hook (`UI/MailCompose.lua:310`) needs the mail compose window open and Shift held. Neither runs on a plain left click on a player name.

## Root cause
not found yet

## Fix
- Change: <files and what changed>
- Regression test: <test name; FAIL before, pass after>
- Protocol / schema: <unchanged | decision>
- CHANGELOG: <"Fixed: ..." line under Unreleased>

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua` | OFFLINE | <output line> | | |
| reported symptom gone | <in-game steps> | NOT-VERIFIED | needs the user | | |

## Open questions
- Which "guild tab": the game's guild roster (Guild & Communities window) or the Guild chat tab? (needs: reporter)
- The actual error text: first lines of the Lua error (BugSack/BugGrabber or the default error frame), especially the file name in it, which says which addon threw it. (needs: reporter)
- Does it still happen with only ProfessionShare enabled? (needs: reporter)
- Was it sent as type "Bug" in the Feedback tab? Only bug-type messages carry a log; feedback arrives only while the developer's character is online at the same time as the sender. (needs: reporter, developer)

## Accepted gaps
- none yet
