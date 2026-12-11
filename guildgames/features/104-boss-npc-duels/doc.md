# Boss NPC duels

Status: verifying | Since version: 1.6.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A companion duel against an elite, rare or world boss NPC is harder and pays more. Elite NPCs field at least half
elite creatures, rare NPCs and world bosses only elite ones, each boosted by arena levels (+1 / +2 / +4, visible in
DLvl). A world boss always fields six creatures and fights last in its own team as itself, with abilities of its class. The
first win against a world boss pays double AzeCoin and gives its boss trophy, kept on a trophy shelf.

## How to use
- Open a dialog with an NPC (gossip, quest, vendor, trainer); the crossed swords beside the window show the tier, the
  boost, whether it fights in its own team, its team (DLvl), the reward and the trophy.
- Inventory: a "Boss trophies" group lists every trophy (hover: boss, when won).
- Collection > Duels: a trophy icon before the boss's name once it is won; the row's tooltip says it.
- Collection: the trophy icon under the list opens the trophy shelf (round portraits: won in colour, found but not
  beaten greyed; pages of 20).
- Dev: `/ggd npcduel [<npc id> <level> [map] [classification]]` prints tier, fight level (?? marked), whether the boss fights (last), class,
  reward and the team (TLevel, arena level, DLvl, classification, abilities).

## How it works
- Tier (`NpcDuels.Tier`): world boss -> boss, rare and rare elite -> rare, elite -> elite; a "??" level is no tier.
- Fight level (`NpcDuels.FightLevel`): a shown level as is. A "??" level: a real level gathered anywhere (learned or
  shipped library) wins, else the highest lower bound; a boss at least `BOSS_LEVEL` 63; at most 100. The seed text uses
  it, so the team no longer depends on the player's level.
- Team (`NpcDuels.Team`): the elite part, then the boss last (`leadEntry`: name, look, type, class token from the dialog, else the library;
  none without a look or with a type in `NO_TEAM_TYPES`), then the elite part from `Pool({ classes = ELITE_CLASSES })`
  at any level, then the rest as for a normal NPC (no creature twice). Arena level = 1 + level / 10 + `BOOST[tier]`.
  Normal NPC teams are unchanged.
- Lead abilities: `DuelAbilities.ThemedLoadout(type, CLASS_ELEMENTS[class], seed of the npc id)`.
- Reward (`NpcDuels.Finish`): first win per character pays `RewardCoins` (2x for a boss) and arena XP as before; a win
  against a boss gives its trophy when the character has none of it yet (also after a 1.5.0 win).
- Data (SavedVariables): `caught.trophies[npc] = server time` per character (sanitized on load, cleared by the reset
  with wallet); learned library entries `hl = 1` for a "??" bound; dialog sightings add `ty`, `sex`, `pw`, `cb`.
- Messages: `CLIB` entries carry `hl` (additive, docs/protocol.md). NPC duels themselves stay local.
- Generator: `tools/creature_library.lua` keeps `hl = 1` while only bounds are known; a real level replaces them.

## Localization
Tier names reuse "Elite", "Rare", "Boss"; tooltip lines, trophy texts and the shelf in enUS and deDE. Trophies store
only npc ids and times; names come from the library in the client's language (the dialog name for the boss itself).

## Limits and known issues
- Type weights stack with rarity and the boost: against an untrained normal creature at the weakest stat spread
  (-15%), a high-attack beast elite of a boss team can one-shot it at level 60 and 100 (also a plain elite team at
  100). At even spread every boss team creature needs 2+ hits. Open with the user (the 103 type-weight question).
- The shipped library has about 20 elite creatures and none above level 55: high elite teams repeat creatures across
  NPCs until more elites are gathered.
- A world boss without a look from the dialog and none in the library does not fight itself (six library creatures).
- Catch-path sightings (nameplates, throws) also keep "??" as a bound now; the seen list (`caught.collection`) still
  stores the faked level as before.

## Changelog line
- New: boss NPC duels (tiers with elite teams and arena boosts, world boss fighting last in its own team, double reward and boss
  trophies with a trophy shelf); "??" levels gathered as lower bounds.
