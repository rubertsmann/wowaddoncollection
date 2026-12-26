# 198 Duels with other guilds: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-26 11:46 | PLAN | Feature created
- Did: scaffolded `features/198-duels-with-other-guilds/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-26 11:47 | PLAN | Spec written from the user's ten answers
- Did: read the duel, network and library code; asked ten questions; filled spec.md and the verify.md rows
- Result: 11 requirements, 10 tasks; no code changed
- Evidence: spec.md "Decisions"
- Next: user confirms the plan and the order with 196; then T1, the in-game probe

## 2026-12-26 11:51 | PLAN | Technical review of the spec
- Did: checked the spec against the duel, network, name and library code; corrected spec.md and verify.md
- Result: new: outside name reader, whisper fallback, one automatic answer then silence, stop and caps in the library's open mode, cheating note, RF7, missing files. Corrected: RF1 (an outsider is never reported offline, so a duel does not end at once), the `tick` claim. T2 and T5 are now L. No addon code changed, no suite run
- Evidence: scratch script on the library's Utility.lua: target Tess + Brook -> `Tess`, sender `Tess Brook` -> `Tess Brook`, target Mira + Stone -> `Mira Holt` (roster member). The rest is read from code
- Next: user decides channel or whisper only, and the order with 196; then T1, the in-game probe

## 2026-12-26 12:06 | DECISION | Channel stays, temporary local mute
- Did: user confirmed the opt-in channel and chose a temporary mute by the detecting client; spec.md (R12, design, T1, T3, decisions 11-12) and verify.md updated
- Result: no global ban, no automatic block. T1 also probes SAY and YELL, because Classic 1.13.3 blocked addon messages on CHANNEL; unknown for this client
- Evidence: web search (Wowpedia, API_C_ChatInfo.SendAddonMessage); not tested in game. No code changed
- Next: user decides the order with 196; then T1, the in-game probe

## 2026-12-26 12:15 | PLAN | Independent review by a second agent
- Did: 15 findings; checked the main ones in the code; added "Guards", missing files, wider T1/T2/T5 checks and in-game steps
- Result: the plan would have lost the opt-in (`Duels.Settings()` rebuilds the table) and restarted the channel after opt-out (`Channel.Minute`). Not taken over: a separate lockdown wait per channel, the client applies it per player
- Evidence: read `Core/Game/Duels.lua:48-54`, `LibGuildSync/Channel.lua:853`, `DuelRemote.lua`, `NpcDuels.lua`, `CompanionBox.lua:611`, `Store.lua`. No code changed, no suite run
- Next: user decides the order (197, 196, 198) and whether a forfeit pays; then T1, the in-game probe

## 2026-12-26 12:18 | DECISION | Nicknames shown, option to hide them
- Did: user wants others' creature nicknames visible with an opt-out; added R13, changed the text guard, RF6, T8, verify.md
- Result: nicknames on by default; the creature's own name still comes from the local library
- Evidence: n/a, no code changed
- Next: user decides the order (197, 196, 198) and whether a forfeit pays; then T1, the in-game probe

## 2026-12-26 12:26 | DEVIATION | Build started before the probe
- Did: user said to start the implementation. 198 is built now, before 197 and 196. T1 needs two clients, so the probe command and both transports (channel and whisper) are built, not only the one the probe would pick
- Result: forfeit pays nothing (written default). The rows that depend on T1 stay NOT-VERIFIED
- Evidence: n/a
- Next: T2, library open mode

## 2026-12-26 12:51 | BUILD | T2 to T9 and the probe command
- Did: LibGuildSync MINOR 13 (open mode), OutsideDuels.lua, OutsideChannel.lua, second endpoint, button, invite window, question, options, reward, opponents list, `/ggd duel outside [send]`, docs
- Result: built. Fixed on the way: the options were built at load time and called a module listed later in the TOC
- Evidence: `GG_TEST=outside` 17 passed, 0 failed; `test_load` 36 passed, 0 failed; `duel_` 91 passed, 0 failed; libguildsync 59 passed, 0 failed; professionshare 772 passed, 0 failed
- Next: full suite and deploy; then T1 with two clients (user)

## 2026-12-26 12:51 | VERIFY | Instance compatibility review
- Did: followed every new client read in Api.lua, Duels.lua, DuelInvite.lua, OutsideChannel.lua to its use
- Result: no findings; hidden values become nil and the button stays away. READ-ONLY, not run in a dungeon
- Evidence: Api `read` / `NotSecret` before every comparison; sends have maximumWaitSeconds 20 to 300
- Next: full suite and deploy; then T1 with two clients (user)

## 2026-12-26 13:37 | TEST | Self tests for one player, full suite, deploy
- Did: `UI/SelfTest.lua` (dev build only) with `/ggd testoutside`, `testinvite`, `testtour`, `testall`, `testclean`; a load test for them; README and the checklist in verify.md
- Result: green offline and deployed; the commands have not run in the game yet
- Evidence: `luajit tests/run.lua` -> 924 passed, 0 failed; `GuildGames-Dev: 134 files, 4 written, 0 removed`
- Next: user restarts the game and runs `/ggd testall`, then `/reload`; read the "selftest" journal lines. T1 with two clients stays open

## 2026-12-26 14:11 | TEST | First in-game run found that the hidden channel sent nothing; fixed
- Did: read the saved journal and message traces of `/ggd testall` (13:58). `OutsideChannel.Start` now calls `channel.Init()`: without it the library's driver never served this channel and every message was dropped as too old. The test's network now serves only channels the driver knows. `UI/SelfTest.lua`: the invented player is "Testrival Selftest" through `Utility.ExactName` (this client cuts "-Realm" off, so the test looked for a name nobody had); `testclean` also unblocks the old spelling; the "not shown" checks no longer depend on the name
- Result: both faults fail offline without their fix and pass with it; not yet repeated in the game
- Evidence: in game 7 passed, 4 failed, 2 skipped (channel joined as no. 6, own whisper arrived, own channel message did not); `GG_TEST=outside` 12 passed, 5 failed -> 17 passed, 0 failed; `GG_TEST=test_load` 37 passed, 1 failed -> 38 passed, 0 failed; whole suite, one process per file: 924 passed, 0 failed
- Next: deploy; user: `/reload`, wait 20 s, `/ggd testclean`, `/ggd testall`, `/reload`. T1 with two clients stays open

## 2026-12-26 14:13 | BUILD | Deployed the fixed build
- Did: `python tools/pipeline/deploy.py guildgames`; no new files, `/reload` is enough
- Result: the fixed channel and self tests are in the game folder
- Evidence: `GuildGames-Dev: 134 files, 1 written, 0 removed`
- Next: user: `/reload`, wait 20 s, `/ggd testclean`, `/ggd testall`, `/reload`; then read the selftest lines

## 2026-12-26 14:16 | VERIFY | Self test green in the game
- Did: read the saved journal of the second `/ggd testall` (14:14, fixed build)
- Result: the hidden channel carries my own messages; invite, decline, block pass; one skip (no player targeted)
- Evidence: journal "PASS channel: my own message came back", "PASS testall: 36 passed, 0 failed, 1 skipped"; no ERROR or WARNING lines
- Next: T1 with a second client in another guild

## 2026-12-26 14:30 | TEST | Crowd simulation; a busy channel swallowed invites, fixed
- Did: `tests/test_outside_crowd.lua` (real channel code, simulated crowd; shared network in `tests/outside_network.lua`). `OutsideDuels.lua`: hidden channel and whispers counted apart (4000 / 300 a minute), an answer I asked for always counts, seen and counted lists hold 3000 players. `OutsideChannel.lua`: at most 2 messages a minute of the hidden channel go into the trace
- Result: before, no invite arrived with 300 active players, and 50 were enough to push the guild's messages out of the trace; now invite and duel work with 50 to 5000. Above 4000 messages a minute some players may not be known as taking duels. The crowd's behaviour is an assumption (up to 1 question a minute each)
- Evidence: `GG_TEST=outside` 17 passed, 4 failed -> 22 passed, 0 failed; all tests outside Survivor 804 passed, 0 failed (Survivor not repeated, not touched); deployed, copies compared
- Next: T1 with a second client in another guild
