# 109 Innkeeper healing: spec

- Status: verifying
- Created: 2026-12-11
- Target version: 1.6.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)
- Depends on: 108 (wounds); 106 (the dialogue window, reused); 107 (how an innkeeper is recognised)

## Goal
At an innkeeper, a tab on the right side of the NPC dialog opens the GuildGames dialogue window. There the innkeeper talks about rest and heals your wounded and fainted companions.

## Requirements
- R1: On GOSSIP_SHOW, the dialog counts as an innkeeper's when an option of `C_GossipInfo.GetOptions()` has `icon == 132052` (feature 107; the option ids differ per innkeeper, so the icon is the only signal). This works in any language.
- R2: Then a tab shows on the right edge of `GossipFrame`, touching the frame and overlapping nothing:
  - an icon only, a heart or bandage, with a tooltip "Rest your companions" plus how many are wounded or fainted;
  - it hides when the dialog closes;
  - only shown when I have companions.
- R3: A click opens the dialogue window from feature 106 (`UI/NpcDialogueView.lua`) with the innkeeper's portrait and name, and a healing conversation:
  - **companions wounded or fainted:** 1-3 pages, then the replies "Heal my companions" and "Not now";
  - **nobody hurt:** a page like "Your companions look well rested.", with only a leave reply.
- R4: "Heal my companions" sets every companion to full health (`Wounds.HealAll`). Then the window plays the healing parade (R4b) and closes. It also gives:
  - a chat line "{name}: your companions are rested ({count})";
  - a sound;
  - a short particle effect on the window, following the clean-UI rule for actions.
- R4b: Healing parade, in the dialogue window's 3D portrait. Each healed companion shows in turn, at most 1 second each (`PARADE_SECONDS = 1`):
  - it starts in the death pose (`ModelView` "dead", id 6);
  - then it gets up into idle or a celebration (a new `ModelView.ANIMATION.cheer`, with idle as the fallback when the model has no cheer);
  - its name shows in the text box while it is shown;
  - at most `PARADE_MAX = 6` companions, the most wounded first, then a line "and {n} more";
  - a click on the window or Escape skips the parade.
- R5: The dialogue window takes a generic conversation as `{ npc, pages, replies = { { id, text, style } }, onReply }`. The NPC duel dialogue becomes one user of it, and its behaviour does not change.
- R6: The healing texts live in the data file (`Core/Data/NpcDialogueData.lua`), in a new `INNKEEPER` section. It holds generic dialogues plus optional entries per innkeeper id, with the same placeholders plus `{wounded}` and `{fainted}`. They are checked by `NpcDialogue.Check` and are English only, like feature 106. The skill `guildgames-new-npc-dialogue` gets a section on it.
- R7: Healing is free (D4). It also revives fainted companions to full.
- R8: `/ggd innheal [wound]`, dev only: opens the healing dialogue without an innkeeper. `wound` first sets random wounds, so the dialogue can be tested.
- R9: Offline tests: innkeeper detection on option lists (the 107 data, a non-innkeeper, an empty list); tab layout; the generic conversation path; HealAll; the check of the data section.

## Non-goals
- An extra line inside the dialog's own option list. The user prefers it, but `GossipFrame` is the modern ScrollBox frame: an addon cannot add a real option, and inserting a fake row into its data provider risks breaking the frame or selecting a wrong option. The tab is the user's accepted alternative (D5).
- Healing with items: feature 112. Healing at other NPCs: not planned.
- Changing the innkeeper's own options or the hearthstone binding.

## Design
- `Core/Game/Api.lua`: `Api.GossipOptions()` returns `{ { icon, id } }` from `C_GossipInfo.GetOptions()`, guarded and with secret values checked.
- New `Core/Minigames/Innkeeper.lua` (pure):
  - `Innkeeper.BIND_ICON = 132052` (no option id: it differs per innkeeper);
  - `IsInnkeeper(options)`;
  - `Conversation(npc, summary, player, seed)`, which builds pages and replies from the `INNKEEPER` data through `NpcDialogue.Fill`.
- `Core/Data/NpcDialogueData.lua`: an `INNKEEPER = { GENERIC = { hurt = {...}, well = {...} }, NPCS = { [id] = ... } }` section; `NpcDialogue.Check` covers it.
- `UI/NpcDialogueView.lua`:
  - `Open(npc)` stays (the duel path) and calls a new `OpenConversation(conversation)`;
  - the reply rows come from `conversation.replies` (up to 2 rows, so the layout is unchanged);
  - `Reply(id)` calls `conversation.onReply(id)`.
- New `UI/InnkeeperTab.lua`:
  - on GOSSIP_SHOW and GOSSIP_CLOSED: `Api.GossipOptions()`, then `Innkeeper.IsInnkeeper`, then show or hide;
  - a pure `Layout(frameWidth, frameHeight)` gives the tab rectangle on `GossipFrame`'s right edge, below its close button;
  - built with `CreateIconButton` and a new `ICON_BUTTON` kind `rest`.
- Heal: `Wounds.HealAll(roster)` from feature 108, then a chat line, a sound and particles (`UI/Particles` or the existing effect helper, whichever 104-106 used).
- `UI/DuelDev.lua`: `/ggd innheal [wound]`.
- Data shape change: none beyond 108. Message shape change: none.

## Tasks
- [x] T1 (S): `Api.GossipOptions`, plus `Innkeeper.IsInnkeeper` with tests on the 107 option list (true), a vendor's (false), empty and garbage. Verify: `tests/test_innkeeper.lua`.
- [x] T2 (M): the dialogue window takes a generic conversation, and the NPC duel path goes through it unchanged. Verify: the existing test_load dialogue tests stay green, plus a test with custom replies.
- [x] T3 (M): the `INNKEEPER` data section, `Innkeeper.Conversation`, and Check coverage. Verify: test_innkeeper (hurt, well, an entry per id, placeholders) and test_npc_dialogue's check of the shipped data.
- [x] T4 (M): `UI/InnkeeperTab.lua`: layout plus overlap test against GossipFrame's close button and edge; show and hide on GOSSIP_SHOW and GOSSIP_CLOSED; tooltip. Verify: test_load with a stub GossipFrame and the 107 options.
- [x] T5 (S): the heal reply: HealAll, chat line, sound, particles. Verify: test_load, wounded companions end at full health.
- [x] T5b (M): the healing parade, using `ModelView` through `PetView.Portrait` (dead pose, then cheer or idle, at most 1 s each, at most 6, skip on click or Escape, then close). The order and timing come from a pure `Innkeeper.Parade(healed)`. Verify: test_innkeeper order and cap, test_load timer steps and the skip.
- [x] T6 (S): `/ggd innheal [wound]`. Verify: test_load.
- [x] T7 (S): locale (deDE for the tab tooltip and chat line; the dialogue text stays English), README, CHANGELOG, doc.md, the skill section. Verify: the locale test.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: an innkeeper whose dialog opens straight into the vendor window (no GOSSIP_SHOW): no tab. Accepted; noted in doc.md. Pinned by: T4 (no tab without GOSSIP_SHOW).
2. RF2: the gossip dialog closes while the healing dialogue is open. The dialogue stays usable, because healing needs no open gossip. Pinned by: T5.
3. RF3: `GetOptions` returns nil or secret values, or throws. No tab, no error. Pinned by: T1.
4. RF4: other addons that reskin or move `GossipFrame` (ElvUI and the like). The tab is anchored to the frame, not the screen, and placed from its live size. Pinned by: T4 (layout from width and height).
6. RF6: a model that has no cheer or death animation, or a companion with no 3D model (paw fallback). The parade still steps on time with the fallback pose or icon. Pinned by: T5b.
7. RF7: the window closed, or a duel starting, in the middle of the parade. The timers stop and no step touches a hidden view. Pinned by: T5b (view token, as ModelView.Play does).
5. RF5: healing during a running duel. The heal reply is refused while `Duels.Busy()`, with a line saying why. Pinned by: T5.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged, local only.
- [x] Stored data: none of its own; it writes `hpPct` from feature 108.
- [x] Trust model: n/a. Only the NPC name from the client is shown; it is escaped as in feature 106.
- [x] Localization: detection by icon and id, not text. The dialogue stays English (as in 106); the tooltip and chat line come from the locale, with deDE.
- [x] Load order: `Core\Minigames\Innkeeper.lua` after NpcDialogue.lua; `UI\InnkeeperTab.lua` after NpcDialogueView.lua; both TOCs and `tests/run.lua`. Needs a game restart.
- [x] Packaging: n/a (shipped folders).
- [x] UI layout: the tab's rectangle against GossipFrame's edge and close button; the dialogue window keeps its layout.
- [x] 3D models: the innkeeper portrait goes through `PetView.Portrait`, as in 106.
- [x] Tests: `tests/test_innkeeper.lua` plus test_load.
- [x] Docs: README, CHANGELOG, doc.md, the skill `guildgames-new-npc-dialogue`.

## Decisions (user answers and design choices, newest last)
- 2026-12-11: user: the healing starts from a tab at the dialog. The best way would be an extra line in the dialog; a tab on the right side is also fine. The healing conversation reuses the NPC duel dialogue window.
- 2026-12-11 (D5): a tab, not a line in the list. The modern ScrollBox frame offers no safe way to add a row (see Non-goals).
- 2026-12-11 (user, D4): healing at the innkeeper is free.
- 2026-12-11 (user): innkeeper visuals: the 3D view shows each healed companion one after another, going from the death pose to idle or a celebration, at most 1 second each.
- 2026-12-11 (proposed): the parade shows at most 6 companions (the most wounded first), then "and {n} more", so a large roster doesn't mean a long wait.
- 2026-12-11 (D6, build): the innkeeper data has three kinds, `hurt`, `fainted` and `well`, picked from `Wounds.Summary`, so no page says "0 fainted". Placeholders: `{name}`, `{player}`, `{wounded}` (hurt, fainted included) and `{fainted}`. The duel placeholders are errors in this section.
- 2026-12-11 (D7, build): the dialogue window keeps its two reply rows (`widgets.fight` and `widgets.leave` are rows 1 and 2) and colours each by the reply's style. `Reply(id)` closes the window first, then calls `onReply`. The heal reply re-opens the window in parade mode.
- 2026-12-11 (D8, build): parade step: the death pose (`dead`, id 6), after `RISE_SECONDS = 0.35` the new `cheer` animation (EmoteCheer 68, EmoteRoar 74, EmoteLaugh 70, else standing) with a green sparkle burst, the next step after 1 s. The visit seed is the innkeeper id plus the hour. The tab sits 64 px below the dialog's top, outside its right edge. Heal sound: LEVELUP (UI_EPICLOOT_TOAST as fallback).

## Open questions
- none (the home inn check passed: the option shows there, feature 107)
