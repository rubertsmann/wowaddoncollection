# 129 Kiss challenge with medallion reward: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-15 07:53 | PLAN | Feature created
- Did: scaffolded `features/129-kiss-challenge-with-medallion-reward/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-15 07:56 | PLAN | Planned, waits for 128
- Did: filled spec.md (goal, requirements, design outline, tasks)
- Result: status planned; split from 128 by the user
- Evidence: spec.md
- Next: start after the in-game QA of 128 (one feature at a time)

## 2026-12-15 08:40 | DECISION | Live tomorrow: a special pool with a start time
- Did: read the rotation: a client freezes the week's set when it first sees it, so W51 is frozen everywhere; a pool append only moves unseen weeks from a Monday
- Result: new `Challenges.SPECIAL` with `from = 2026-12-16 00:00 UTC`, joined into the running week by `Challenges.Week(weekKey, now)`; rotation unchanged
- Evidence: spec.md Decisions
- Next: build

## 2026-12-15 09:05 | BUILD | T1-T5 metric, special pool, item reward, emote hook, 5 rows
- Did: Core/Data/Challenges.lua (METRICS.kiss, SPECIAL, Week(weekKey, now) + joinSpecials, kissed per week + sanitizer, scopeStep/nextValue, payGoal items, event.items); Core/Minigames/Items.lua (Give count); Core/Game/Api.lua (HookEmote); Core/Game/ChallengeTracker.lua (OnEmote, hook in Start, item chat line); Core/View/Model.lua (reward text, Week now); UI/ChallengesView.lua (5 rows of 40 px, LayoutBottom); UI/DungeonDev.lua (book count); deDE; README; CHANGELOG; tests in test_challenges (4 + pools guard), test_challenge_tracker (3), test_challenges_ui (1 + row count)
- Result: green; my first expected W51 set in a test was a guess and failed, replaced by WeekSet-derived lists
- Evidence: `luajit tests/run.lua` -> `676 passed, 0 failed`
- Next: deploy, in-game check after 2026-12-16 00:00 UTC; the release must ship today for players to see it tomorrow

## 2026-12-15 09:45 | BUILD | Dev commands to test before Wednesday
- Did: UI/ChallengeDev.lua `/ggd ch special [now]` (lists specials; `now` moves their start to now, session only), `/ggd ch add <taskID>` (a weekly task into this week, dev database), `/ggd ch emote on|off` (prints every emote the tracker sees via `Tracker.emoteProbe`); README dev line; 3 tests in tests/test_challenge_dev.lua
- Result: green; deployed (dev build only: the live build loads no ChallengeDev)
- Evidence: `luajit tests/run.lua` -> `684 passed, 0 failed`
- Next: in game (dev build): `/ggd ch emote on`, target an NPC, `/kiss` -> the emote line; `/ggd ch special now` -> 5th row; kiss 15 NPCs -> 25 medallions

## 2026-12-15 10:05 | DEVIATION | /kiss did not count in game: hook C_ChatInfo.PerformEmote too
- Did: user report "started the kiss challenge but kiss didn't register"; the dev SavedVariables hold kiss15 in W51 but no `caught.challenge.kiss` line and no error. No client UI source on disk. Hypothesis: this client sends slash emotes through `C_ChatInfo.PerformEmote` (DoEmote only an alias), so the DoEmote hook never runs. `Api.HookEmote` now hooks both and returns the hooked names; the tracker journals them ("emote hooks"); `/ggd ch emote on` prints the hooks and which one saw each emote
- Result: green; deployed
- Evidence: `luajit tests/run.lua` -> `685 passed, 0 failed`
- Next: user: /reload, `/ggd ch emote on` (shows the hooked functions), target an NPC, `/kiss`, report the printed line; if no line appears, neither function is used and detection must move to CHAT_MSG_TEXT_EMOTE

## 2026-12-15 10:15 | NOTE | Released in GuildGames 1.13.0
- Did: release commit c8107ab, tag guildgames/v1.13.0 pushed, dist zip built (reproducible), CurseForge file 10322455
- Result: user confirmed the in-game look and use of the Items tab before the release; the remaining in-game rows stay open
- Evidence: `luajit tests/run.lua` -> `686 passed, 0 failed`
- Next: in-game checks of verify.md on the live build, then status done
