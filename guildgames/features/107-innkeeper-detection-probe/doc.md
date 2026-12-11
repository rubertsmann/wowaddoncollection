# 107 Innkeeper detection probe: documentation

## What it is
A probe, with no player-facing feature. It checks whether GuildGames can recognise an innkeeper's dialog. The answer is yes.

## How to use it (dev build)
`/ggd innprobe [label]`. With an NPC dialog open it reads at once; otherwise it waits for the next dialog or vendor window. The output goes to chat and to the journal (`caught.innprobe`), and `/reload` saves it.

## Result
An innkeeper dialog is recognised by an option with icon 132052 (the binder icon) in `C_GossipInfo.GetOptions()` at `GOSSIP_SHOW`. This works in any language. The option id differs per innkeeper, so it is no signal. The tooltip title and `IsResting()` are not usable. Full table: `docs/api-findings.md`.

## Limits
Checked at two innkeepers (Undercity, and Orgrimmar after hearthing home) on a German client. Not checked: a non-innkeeper control NPC.

## Verification
[verify.md](verify.md)
