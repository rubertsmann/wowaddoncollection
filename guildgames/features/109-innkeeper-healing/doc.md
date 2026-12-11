# Innkeeper healing

Status: verifying | Since version: 1.6.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
At any innkeeper that can set your hearthstone, a green rest tab shows on the right edge of the NPC dialog. A click opens the GuildGames dialogue window. There the innkeeper talks about your companions and, if any are wounded or fainted, heals and revives all of them for free. Then each healed companion lies in the portrait and gets up, one after another.

## How to use
- UI: talk to an innkeeper and click the green tab on the right of its dialog. "Please, tend to my companions." heals; "Not now, thank you." closes the window. A click on the window, Escape or the close button skips the parade.
- Commands (dev build): `/ggd innheal [wound]` opens the conversation without an innkeeper (the target's, else a stand-in); `wound` wounds the roster first.

## How it works
- Detection: on `GOSSIP_SHOW`, `Api.GossipOptions()` reads `C_GossipInfo.GetOptions()`. `Innkeeper.IsInnkeeper` looks for an option with icon 132052 (the binder icon, feature 107).
- Data (SavedVariables): nothing new; healing writes the `hpPct` / `hpAt` fields of feature 108 (cleared at full health).
- Messages: no change; local only.
- Modules:
  - `Core/Minigames/Innkeeper.lua` (pure): detection, the conversation (kinds `hurt`, `fainted`, `well`), the parade order (most wounded first, at most 6, plus "And n more.").
  - `Core/Data/NpcDialogueData.lua`: the `INNKEEPER` section, checked by `NpcDialogue.Check`.
  - `UI/NpcDialogueView.lua`: generic conversations (`OpenConversation`), the parade (`Parade`, `ParadeStep`). The NPC duel dialogue uses the same path.
  - `UI/InnkeeperTab.lua`: the tab, its tooltip, `Heal` (refused during a duel).
  - `UI/ModelView.lua`: a new `cheer` animation.

## Localization
- The innkeeper's dialogue is English only, like the NPC duel dialogue (feature 106).
- The tab tooltip, the chat line, the parade lines and the refusal are in the locale, with deDE.
- Detection uses the option icon, not text, so it works in every client language.

## Limits and known issues
- An innkeeper whose dialog opens straight into the vendor window fires no `GOSSIP_SHOW` and gets no tab.
- The tab can't be a line inside the dialog's option list: the modern ScrollBox frame offers no safe way to add one.
- Checked only on the Mainline `GossipFrame` (338x495). A reskinned dialog keeps the tab at its right edge.

## Verification
[verify.md](verify.md)
