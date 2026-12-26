# Boss signature moves

Status: verifying | Since version: 1.23.0| Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
20 dungeon bosses teach a move of their own instead of a shared template. 26 more bosses got a better fitting template.

| Boss | Dungeon | Move | What it does |
|---|---|---|---|
| Taragaman | ragefire | Infernal Uppercut | A burning uppercut: heavy damage, and the target flies off; a random living member of its team takes its place. |
| Mutanus | wailing | Endless Nightmare | A solid hit; 85% chance the target is trapped in a nightmare for up to 3 turns, until something hits it. |
| VanCleef | deadmines | Defias Ambush | Three quick stabs from the shadows that no block or shield stops. |
| Arugal | shadowfang | Worgen Curse | The target turns feral: heavy damage, its defense drops by one stage, and for 2 turns it may only use attacks. |
| Aku'mai | blackfathom | Abyssal Cloud | A solid hit in a cloud of venom: the target is poisoned for 10% a turn for 4 turns. |
| Thermaplugg | gnomeregan | Walking Bomb | Lights the fuse for a turn, then the bomb goes off: enormous damage, and the user takes 15% of it. |
| Razorflank | razorfenkraul | Purity | The next hit before its next turn deals nothing, and it heals 15% a turn for 3 turns. |
| Herod | scarlet | Whirlwind | Spins with its blade and strikes 3 to 5 times; dizzy afterwards, its own defense drops by one stage. |
| Whitemane | scarlet | Resurrection | Heavy holy damage; once per duel it also brings a fainted member of its team back with 35% health. |
| Amnennar | razorfendowns | Coldbringer's Armor | An icy strike that chills the target: its attack drops by one stage; ice absorbs up to 20% of the user's health for 3 turns. |
| Archaedas | uldaman | Awaken the Guardians | Only below 66% health: stone guardians awake and strike 3 to 4 times. |
| Gahz'rilla | zulfarrak | Freeze Solid | Heavy frost damage; 70% chance the target is frozen solid and skips its next turn. |
| Theradras | maraudon | Heart of Stone | Hurls a boulder, then turns to stone: its defense rises by one stage and 20% of its health is shielded for 3 turns. |
| Eranikus | sunkentemple | Emerald Slumber | A solid hit; 60% chance of sleep for up to 2 turns, and nature abilities deal 40% more for both sides for 4 turns. |
| Thaurissan | blackrockdepths | Avatar of Flame | Becomes living fire: a solid hit, its attack rises by one stage, and fire abilities deal 40% more for both sides for 4 turns. |
| Drakkisath | blackrockspire | Conflagration | Sets the target ablaze for 7% a turn for 3 turns; 35% chance it panics and skips its next turn. |
| Gordok | diremaul | Berserk Charge | The king charges: enormous damage in one hit, but its own defense drops by one stage. |
| Gandling | scholomance | Shadow Portal | Banishes the target: a random living member of its team takes its place; shadows absorb up to 20% of the user's health for 2 turns. |
| Rivendare | stratholme | Death Pact | Heals the user by 35% of the damage dealt, and the target decays for 5% a turn for 3 turns. |
| Balnazzar | stratholme | Unmasked | Drops the disguise: heavy damage, everything harmful on the user ends, and its other abilities are ready again. |

## How it works
- `DuelAbilities.BOSS_SIGNATURES[npc]`; the id stays `boss<npc>`, the book `tomeBoss<npc>`, so nothing is converted.
- Effect `revive { pct }`: the first fainted slot returns; `side.revived` limits it to once per duel and side.
- `show = "spin"`: one full turn of the user's model per hit; dropped with reduced battle effects.
- Another signature: add the npc to `SIGNATURES` in `tools/boss_move_data.py`, run it, add the table entry and DE text.

## Limits and known issues
- Only the last two bosses of a dungeon still give their own move (feature 197); the others stay learnable from owned books.
- A companion that already knows one of these moves gets the new move with the update.

## Changelog line
- Player line: 20 dungeon bosses teach a signature move, such as Herod's Whirlwind. Learned moves change too.
