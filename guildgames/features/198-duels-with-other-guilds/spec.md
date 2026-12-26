# 198 Duels with other guilds: spec

- Status: verifying
- Created: 2026-12-26
- Target version: a later GuildGames minor
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | builds on 091 (messages), 092 (nameplate button), 140/143 (pause, dungeons)

## Goal
Players who opted in can start a companion duel at the nameplate of a nearby player from another guild, or without one.

## Today (read in code 2026-12-26)
- Everything goes over GUILD (`Communication.lua`, `guildOnly`); `Guard.Accept` rejects CHANNEL and WHISPER.
- Without a guild the channel never starts (`Channel.Start` returns unless `IsGuilded()`).
- `DuelSession.CanInvite` hides the button for non-members. Version and companion count come from the guild record,
  which a stranger does not have.
- Both clients compute the duel, so both need exactly the same addon version.
- A stranger's name does not survive our name code. `Api.PlayerFacts` joins both `UnitName` values with "-", and
  `CanonicalName` drops the surname as if it were a realm, then fills surnames in from the guild roster. Run against the
  library: a target "Tess" + "Brook" becomes `Tess`, while the sender "Tess Brook" stays `Tess Brook`; a stranger "Mira" +
  "Stone" becomes the guild member `Mira Holt`. That a target returns its surname second is assumed (T1).

## Requirements
- R1 Opt-in: every player, new or existing, is asked once. Off until they say yes; closing the prompt means no and it
  does not come back. The setting is in the options.
- R2 While off: no channel joined, nothing sent, nothing from outside the guild read.
- R3 The hidden channel only tells who is open to duels (addon version, has companions). Invite and duel go by addon
  whisper between the two players.
- R4 The duel button shows at an opted-in player of another guild with the rules of guild duels: near each other,
  same version, out of combat, same faction, a companion each. Inside a dungeon 143's rule stays (no range check).
  No list of available players.
- R5 The invite window also shows the inviter's guild, or "no guild", and has Accept, Decline and Block.
- R6 Limits: after a decline or an unanswered invite that player cannot ask me again for 5 minutes; ignored and
  blocked players never reach the window. A player gets at most one automatic answer per 5 minutes, then silence.
- R12 Spam: a client that gets far more messages from a player than a duel needs mutes them for 15 minutes, for itself
  only. Nothing is told to other clients, and a mute never becomes a block by itself.
- R13 Nicknames of other players' creatures are shown. An option "Show other players' creature nicknames" (on by default)
  hides them in duels and in the opponents list; the creature's own name shows instead. My own nicknames always show.
- R7 Block list, shared by the account's characters: add from the invite window and the opponents list, view and
  unblock in the options. A blocked player sees "declined" or no answer, never that they are blocked.
- R8 The first win of the day against another guild pays 20 AzeCoin.
- R9 A list of opponents from other guilds, like the NPC duel list: name, guild, won, lost, last duel, and both teams
  of the last duel.
- R10 Works for players without a guild.
- R11 Guild boards, dailies, weeklies, records and creature sharing stay guild-only. Members of the same guild keep
  duelling over GUILD, whatever this setting says.

## Non-goals
- Opponent list or matchmaking, duels at a distance, the other faction, rankings between guilds, duels between
  different addon versions.

## Design
**Transport.** A second LibGuildSync channel object with its own prefix (`GGDuel`, dev `GGDuelDev`), its own Codec
instance and protocol 1.0; `GGames` stays 2.x and `guildOnly`. It shares the one send budget and the lockdown wait. The
library gets an additive "open" mode; the default gate does not change. Open mode needs:
- start without a guild or roster, and a stop (opt-out: inactive, queue and buffers cleared), which does not exist today;
- no roster request, HELLO or records in `Start`, `Minute` and `Tick`;
- an `accept(sender, chatChannel)` callback before anything is parsed or buffered;
- caps per sender and in total for `buffers`, `lastHeardAt` and `lastRejectionTraced`, which only the guild bounds today;
- the CHANNEL number looked up at send time (it can change), and a maximum wait for `DUEL`, `HI`, `ASK`;
- its own incompatible-version text (today's says "a guild member").

**Names.** Outside players get their own reader: surname from the second `UnitName` value unless `IsRealmSpelling`, as
`Guild.MyBaseName` does, and never completed from the roster. Sender, nameplate, seen list, blocks and opponents all use
that one form.

**Hidden channel** (name and password are in the addon files, so it is hidden, not secret; treat all of it as public):
- Joined some seconds after login, so the player's usual channel numbers stay; never shown in a chat window; left on
  opt-out.
- `HI {ver, c}` on join and every 10 min with jitter (`c` = 1: has a companion).
- `ASK {to}` when I target a player I have not heard from, at most once per player per minute; they answer `HI`, at most
  once per minute however many ask.
- Seen players: memory only, at most 200, forgotten after 25 min.
- Anyone who reads the files can join, see who is online with the addon and whom they target (`ASK`), and, if custom
  channels work as usual, take the channel over (password, kick, ban).
- Fallback when it cannot be joined (taken over, ten slots full): `ASK` goes by whisper to the targeted player and
  `HI` comes back the same way. A whispered `HI` counts only from a player I asked.

**Duel by whisper.** The existing `DUEL` messages and `DuelRemote.Parse`, plus `g` (guild name) on `inv`. A second
endpoint (`Duels.outsideEndpoint`) sends by whisper.
- `endpoint:OnMessage` must also check that the running duel belongs to this endpoint. `Tick` already sends through the
  duel's own endpoint.
- Limits and blocks run before the endpoint: `_onInvite` answers every `inv`, so a stranger could make me send without end.
- Automatic mute (memory only): messages counted per sender (the server supplies the name), before parsing. Muted = dropped
  without an answer. It ends by itself, also for a repeat offender; blocking stays the player's choice. A total limit for
  all outside senders covers someone changing characters; it never drops the opponent of the running duel. The numbers
  come from the message count of a real duel (T5).
- Route: my guild name equals the target's (`GetGuildInfo`) = GUILD, else whisper; not the roster, which may not be loaded.
  Crossed invites keep the lower id (`InviteBefore`) across both endpoints.
- Shown guild: the client's own value when the inviter is visible, else `inv.g`, which the sender can invent.
- Distance is checked by the inviter's client only, as in guild duels.

**Guards** (from the independent review)
- Names: a `nameOf` option in the library's open mode and in the `DuelRemote` endpoint replaces `CanonicalName` in
  `Channel.OnAddonMessage` (sender and "is it me"), `SendChunk` (whisper target), `DuelRemote`'s own `canonical()` and
  `Api.GroupMemberInCombat`. Without the last one an outside opponent's combat in my dungeon group is not seen as a pause.
- Setting: `Duels.Settings()` rebuilds `ui.duels` on every call; it must keep `outside`, nil included.
- Opt-out: sets a disabled flag that `Channel.Start` checks, or `Channel.Minute` starts the channel again.
- Opt-out or Block during an outside duel ends it: `end` is sent first, then the channel stops (after 5 s at the latest).
  The opponent of the running duel is never muted; above a hard cap the duel ends instead.
- Invite windows: at most one from outside every 2 minutes over all strangers, silent beyond that. A guild invite
  replaces a waiting outside invite. For an outside invite the companion box closes on accept, not on the invite.
- Same guild: the receiver refuses an outside invite from a roster member or a player with my guild name; no button
  until the target's guild is known; checked again before the reward.
- Strangers' text: the outside endpoint replaces `n` by the local creature library's name for the npc id (else
  "Companion") before the session is created. `nk` stays, cleaned by `CleanNickname`. The option (R13) is applied when a
  name is drawn, so it works at once, also mid-duel and for old entries; the opponents list keeps `n` and `nk` apart
  (`keptFighter` merges them today).
- State replies: `Receive` answers every wrong `pz` / `rs` at once; at most one reply every 3 seconds per duel.
- Send results: a channel throttle is retried and an offline target ends the duel, with the codes T1 shows. The
  lockdown wait stays shared, the client applies it to the player. "No player named" lines: only for names just
  whispered, and never touching a secret line.
- Presence: a total cap on `ASK` (6 per minute), only for friendly players outside my guild and out of combat; no `HI`
  while duel invites are off; `BYE` on opt-out.
- Read-only database (written by a newer version): outside duels stay off and the prompt is not shown.
- Queue: an outside `inv` is dropped after 20 s (receivers refuse it after 30 s). A crossed invite does not start the
  5-minute limit. The mute counts complete messages; chunks have the buffer caps.
- Escape or closing the invite window counts as Decline.

**Files**

| File | Change |
|---|---|
| `Core/Net/OutsideChannel.lua` (new) | the second channel, joining and leaving, `HI` / `ASK` |
| `Core/Minigames/OutsideDuels.lua` (new, pure) | seen players, limits, block list, opponents, daily reward |
| `libguildsync` `Channel.lua`, `Guard.lua`, `Codec.lua` | open mode, library MINOR up; re-embed in both addons |
| `Core/Game/Duels.lua`, `Core/Minigames/DuelRemote.lua` | second endpoint, `inv.g` |
| `Core/Minigames/DuelSession.lua` | `CanInvite`: guild member or seen opted-in player |
| `Core/Game/Events.lua` | route `CHAT_MSG_ADDON` by prefix, start and stop the channel |
| `Core/Game/Api.lua` | join/leave channel, outside player name, guild name of a unit, ignore list |
| `Core/Minigames/NpcDuels.lua` | share its local `keptFighter` / `keptTeam` with the opponents list |
| `UI/DuelInvite.lua`, `UI/DuelPrompt.lua` | facts for outsiders; guild line and Block icon |
| `UI/OutsideDuelsPrompt.lua` (new), `UI/AzeCaughtOptions.lua` | first-start prompt; switch and block list |
| `UI/AzeCaughtPanel.lua` | the opponents section next to the NPC duels |
| `Core/Data/Store.lua`, `Core/Minigames/AzeCaught.lua` | clean `ui.duels`, `duelBlocks` and the `caught.outside*` data on load |
| `UI/CompanionBox.lua` | stays open while an outside invite waits |
| `UI/DuelDev.lua` | the T1 probe command |
| `tests/test_no_sync_whispers.lua` | exempt named files for named patterns only; the guild channel must still never whisper |

**Stored data** (additive, no schema change; each part sanitized on load)
- `db.ui.duels.outside`: nil = not asked, true, false. `allow` = false still refuses every invite.
- `db.ui.duels.nicknames`: false = hide other players' nicknames; kept by `Duels.Settings()` like `outside`.
- `db.duelBlocks[name] = time`: account-wide, at most 200.
- `caught.outsideDuels[name] = { g, w, l, t, last }`: per character, the 100 newest.
- `caught.outsidePaid`: the day of the last paid win (`Wallet.DayOf`).

**Reward.** `Wallet.Earn(me, 20 AzeCoin, "outsideduel", ...)`. Per character, paid once per duel (`DUEL_CHANGED` can fire
again after the end). A win by `ko` or `turns` pays; forfeit, timeout, left, desync, combat and abort do not. The day is
a UTC day (`Wallet.DayOf`). No XP, no challenge progress.

**Cheating (accepted).** A modified client can send maximum stats, wait for my team before sending its own, or pick a
lucky duel id. Guild trust covered this until now. The cost is a lost duel; the reward stays small and never becomes a
ranking.

## Tasks
- [ ] T1 (M) Probe, before anything else: `/ggd duel outside`. Join the channel; send an addon message on CHANNEL, by
  WHISPER, SAY and YELL to a player of another guild. Classic 1.13.3 blocked addon messages on CHANNEL (Wowpedia).
  Verify: which arrive, out of combat, in combat and in a dungeon; "First Surname" can be whispered; whether the channel
  stays joined after `/reload`. Log the raw values: both `UnitName("target")` results, the sender per chat type,
  `GetGuildInfo("target")`, every send result code, and the code and chat line after a whisper to a player who logged
  out. Needs two clients.
- [x] T2 (L) Library open mode. Verify: libguildsync suite (flood caps, stopped stays stopped after a minute tick, start without a guild, default gate
  unchanged); both addons' suites with the new copy
- [x] T3 (M) `OutsideDuels.lua` and the outside name reader. Verify: `test_outside_duels.lua`, with a stranger who shares
  a first name with a guild member and with me; mute starts, ends, and spares a normal duel
- [x] T4 (M) `OutsideChannel.lua` and opt-in state. Verify: off = zero sends and no join; no guild = works; join refused
  = whispered `ASK`
- [x] T5 (L) Second endpoint and `CanInvite`. Verify: a full duel over an in-memory whisper loop, with
  a stranger who shares my or a member's first name; opt-out and Block mid-duel; forged `n` / `nk`; flood of `pz`; group
  member of another guild in combat
- [x] T6 (M) Nameplate button, invite window with guild and Block (220x64 today, needs a new layout). Verify: layout tests, two clients
- [x] T7 (S) First-start prompt. Verify: once, not in combat or an instance, close = no
- [x] T8 (M) Options: switch, nickname option, block list, unblock. Verify: layout test; option off hides every foreign
  nickname (battle view, log lines, opponents list), mine stay
- [x] T9 (M) Reward and opponents list. Verify: second win of the day pays 0; a repeated end event pays once; list order
  and cap
- [ ] T10 (S) deDE, README, `docs/protocol.md`, CHANGELOG, `review-instance-compatibility`

If T1 shows that CHANNEL does not carry addon messages, the whisper fallback becomes the only way and the channel is
dropped; `HI` by YELL is then an option, it reaches only nearby players. If WHISPER fails, stop and come back to the
user: the duel would have to run on the channel.

## Review Focus
1. RF1 Names: the same stranger must get one name from nameplate and sender, and never a guild member's or mine. T1, T3.
2. RF2 A stranger floods, sends garbage or claims another name: refused before buffering, bounded memory, one answer
   and then silence. T2, T3.
3. RF3 Messages of one duel arriving through the other endpoint, or a guild and an outside invite crossing. T5.
4. RF4 Opponent logs out mid-duel: `Guild.IsOnline` returns nil for them, so nothing reports it; the turn timer ends it
   as `left`, without "player not found" lines in chat. T1, T5.
5. RF5 Many opted-in players: `HI` and `ASK` must not use up the send budget shared with ProfessionShare. T4.
6. RF6 Names, guild names and nicknames from strangers: escaped and length-limited; nicknames can be
   hidden (R13), and a forged creature name is never shown. T5, T6, T8.
7. RF7 The channel is taken over or full: duels still work through the whisper fallback. T4.

## Cross-cutting checklist
- [ ] Protocol: `GGames` unchanged; new prefix with its own 1.0
- [ ] Stored data: additive, no schema bump; sanitized on load
- [ ] Trust model: changes. Strangers may reach two message families (presence, DUEL) and only after opt-in;
  README and `docs/protocol.md` must say so
- [ ] Localization: ids and names only on the wire; deDE for all new text
- [ ] Load order: new files in both TOCs, `OutsideDuels` before `Duels`; needs a game restart
- [ ] Packaging: library copy in both addons, no other change expected
- [ ] UI layout: overlap tests for invite window, prompt, options; icons with tooltips
- [ ] 3D models: n/a, the battle view is reused
- [ ] Tests: `test_outside_duels.lua`, `test_outside_channel.lua`
- [ ] Docs: README, CHANGELOG, protocol.md, doc.md

## Decisions
User, 2026-12-26:
1. Transport: hidden channel for presence, whispers for the duel.
2. Finding: nameplate button only.
3. Distance: only near each other.
4. Prompt: everyone once, off until yes.
5. Keep the channel, although a whisper to the target could replace it.
6. Anyone may invite, with limits, plus a block list (accept, decline, block) managed in the options.
7. The same invite window, with the guild shown.
8. Daily limited AzeCoin and a list like the NPC duel list.
9. First win of the day pays 20 AzeCoin.
10. Players without a guild can take part.
11. After the technical review: the channel stays, opt-in (confirms 5).
12. Spam: a temporary mute by the client that detects it, also for a bad actor; no global ban.
13. Creature nicknames of others are shown, with an option to hide them.

Assumed by claude, open to objection: 5 minutes between invites; a mute lasts 15 minutes; reward per character; a forfeit pays nothing;
the nickname option covers guild duels too; the exact same addon version stays required.

## Open questions
- T1's results (needs: game, second player in another guild)
- Order: 197 is decided to come before 196, and both change duels. Recommended: 197, 196, 198, with T1 at any time; the
  first `GGDuel` version and the mute numbers are fixed after 196 (needs: user)
- A loser can deny the reward by forfeiting or leaving. Written: no pay. Alternative: a forfeit after turn 3 pays the
  winner, easier to farm (needs: user)
