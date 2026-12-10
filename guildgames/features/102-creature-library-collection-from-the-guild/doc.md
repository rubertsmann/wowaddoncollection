# Creature library collection from the guild

Status: verifying | Since version: 1.5.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The addon's maintainer can ask every online guild member's client for the creatures it knows. Each client answers with
what the shipped creature library lacks or knows less of; the maintainer's client keeps it, and the next generated
library includes it. NPC teams change when a new library ships.

## How to use
- Maintainer: GuildGames window, bottom left, the beast icon right of the (i) builds button. Click to ask; the tooltip
  shows the last ask (members who answered, creatures, new ones) and the collected total. Collect from the live build:
  the dev build only reaches dev clients.
- Then regenerate: `luajit tools/creature_library.lua "<WoW>/_forever_/WTF/Account/<account>/SavedVariables"` (reads
  seen lists, learned and collected creatures of both saved files).
- Players: answering says so in chat; Options > Companion duels > "Share creature knowledge" turns it off.

## How it works
- Messages (protocol 2.4, additive): `CREQ {id, lib}`, `CLIB {to, id, p, of, loc, e}` (docs/protocol.md).
- `Core/Minigames/CreatureCollect.lua` (pure): `Request`, `Answer` (news only, parts of 60, at most 3000), `Receive`,
  `Summary`, `SanitizeStored`. `Core/Game/CreatureShare.lua`: sending after a random 0-20 s pause, chat line, setting.
- Data: `db.creatures.collected[npc]` (entry + `by`), `db.creatures.last` (the newest ask), `db.ui.creatures.share`.

## Localization
Button tooltip, chat lines and the option in deDE. Creature names travel per language.

## Limits and known issues
- Only online members answer, and only those with a 2.4 version.
- The dev build cannot reach live clients (own prefix).

## Changelog line
- The maintainer can collect the guild's creature knowledge for the next creature library (protocol 2.4).
