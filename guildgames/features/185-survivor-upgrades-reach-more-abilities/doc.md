# 185 Survivor upgrades reach more abilities

- **Volley** (Salve): every ranged attack hits once more per level: one more missile, one more chain lightning
  jump, one more smite or starfall strike. Offered as soon as the tower owns any ranged attack.
- **Reach**: also widens thorns. Thorns hit monsters a little before they touch (about 2 px per level, on top of the
  bramble ring, which reach widens too). Offered with only thorns.
- **Haste**: the barrier waits less and refills faster (12% per level), and revenge needs 12% less damage taken per
  level for a shockwave (still at most one a second). Offered with only the barrier or revenge.

Numbers: `Survivor.WeaponStats` and `Survivor.DefenseStats` in `Core/Minigames/Survivor.lua`.
Verified: [verify.md](verify.md).

Changelog line: Survivor upgrades reach more: volley adds a jump to chain lightning and a strike to smite and
starfall; reach widens thorns; haste refills the barrier sooner and lowers the damage revenge needs.
