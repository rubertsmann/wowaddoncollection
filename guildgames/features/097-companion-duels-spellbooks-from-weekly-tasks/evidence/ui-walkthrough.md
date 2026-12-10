# Abilities, teaching and the spellbook shop: UI walkthrough (design sketch, 2026-12-10)

Placement agreed with the user (Decisions in 096-098). The AZEcaught panel is 300 x 376; sketches, not pixel specs.

## 1. View buttons
Six icon buttons instead of five (48 px wide, 49 px apart, so they fit 300 px):
`[Companion] [Abilities] [Collection] [Arena] [Shop] [Inventory]` - "Abilities" sits right of "Companion"
("Begleiter" / "Fähigkeiten"), icon a spellbook, tooltip "Abilities".

## 2. Abilities view (096 R6, 097 R4)
```
┌──────────────────────── 300 ─────────────────────────┐
│  ◀   Grimfang (Wolf) · Lv 12 · Beast   ▶             │  companion switcher: starts at the active companion,
│      [model 80 px]   weak: Fire  resists: Nature      │  arrows go through the roster (fighting stats on hover)
│ ── Abilities ─────────────────────────────────────── │
│ ┌────────────────────┐ ┌────────────────────┐        │  2 x 2 cards (140 x 64): icon, name, element colour
│ │ ⚔ Attack           │ │ 🛡 Block            │        │  stripe on the left, rarity border (base moves grey),
│ │ Physical · Pow 40  │ │ Physical · CD 0     │        │  one stat line; tooltip: every stat + description
│ └────────────────────┘ └────────────────────┘        │
│ ┌────────────────────┐ ┌────────────────────┐        │
│ │ ▲ Defense Up       │ │ ▲ Attack Up        │        │
│ └────────────────────┘ └────────────────────┘        │
│ ── Your spellbooks (3) ───────────────────────────── │  read-only list (scrolls): "Tome: Flame Lash" in
│  Tome: Flame Lash      Fire · Rare                    │  rarity colour, element · rarity; greyed with
│  Tome: Venom Fang      Nature · Common                │  "already known" when this companion knows it
│  Tome: Blink           Arcane · Common                │
│ Click an ability to replace it with a spellbook.      │  status line (results, refusals)
└───────────────────────────────────────────────────────┘
```
- No companion: "No companion yet." and the catch hint. No books: the list says "No spellbooks. Buy them in
  Shop > Spellbooks or earn them from weekly tasks."
- During a duel or team pick: cards are greyed, tooltip "Not during a duel".

## 3. Teach dialog (097 R4, modal over the panel, like the arena team dialog)
Started only by clicking an ability card (companion and slot are already chosen).
Step 1 - choose a book:
```
┌ Replace Attack on Grimfang ────────────────────── ✕ ┐
│ Choose a spellbook:                                  │
│  ○ Tome: Flame Lash     Fire · Rare   Pow 50 · CD 2  │  owned books; known ones greyed
│  ○ Tome: Venom Fang     Nature · Common              │
│  ○ Tome: Blink          Arcane · Common              │
│                                   [Cancel]  [Next ▸] │
└──────────────────────────────────────────────────────┘
```
No books owned: the dialog shows the hint and a [Go to Shop] button (opens Shop > Spellbooks).
Step 2 - compare and confirm:
```
┌ Replace Attack on Grimfang ────────────────────── ✕ ┐
│   FORGET                      LEARN                  │
│ ┌──────────────┐   ──▶   ┌──────────────┐            │  side by side; better values green, worse red
│ │ ⚔ Attack     │         │ 🔥 Flame Lash │            │  (power, accuracy, cooldown); effects as lines
│ │ Physical     │         │ Fire · Rare   │            │
│ │ Pow 40 Acc100│         │ Pow 50 Acc100 │            │
│ │ CD 0         │         │ CD 2 · burn…  │            │
│ └──────────────┘         └──────────────┘            │
│ ⚠ Attack is gone for good. The book is used up.       │
│ ⚠ Grimfang would have no attack left. (only if true)  │
│                         [◂ Back]  [Learn Flame Lash] │
└──────────────────────────────────────────────────────┘
```
After Learn: the dialog closes, the card turns over to the new ability (short flip), status line
"Grimfang learned Flame Lash. Attack is forgotten." and a journal line. Escape / ✕ / Cancel keep everything.

## 4. Inventory view
Spellbooks are a group "Spellbooks" with their count, no Use button; tooltip = the ability plus "Teach it in
Abilities: click the ability to replace."

## 5. Shop view: sub-sections (098 R4)
A switch at the top of the Shop view: `[ Items ] [ Spellbooks ]` (Items = today's list).
```
┌ Shop ─────────────────────────────────────────────────┐
│ [ Items ] [▸Spellbooks ]                               │
│ Today's spellbooks · new in 5 h 12 min                 │
│ ┌────────────────────────────────────────────────────┐ │
│ │ 📕 Tome: Rake          Physical · Common   100 [Buy]│ │  4 rows (280 x 60): book icon with rarity border,
│ │ 📕 Tome: Hex           Shadow · Common     100 [Buy]│ │  name, element · rarity, price, Buy / "Sold";
│ │ 📘 Tome: Shatter       Frost · Rare        300 Sold │ │  tooltip = the ability
│ │ 📙 Tome: Inferno       Fire · Epic         800 [Buy]│ │
│ └────────────────────────────────────────────────────┘ │
│ Bought Tome: Hex. Teach it in Abilities.               │  status line
└────────────────────────────────────────────────────────┘
```
Legendary day: slot 4 with a gold frame, and the Shop view button glows once that day.

## 6. Elsewhere
- Team pick (093): each roster row shows the 4 ability icons (tooltip).
- Battle view (094): the Attack menu shows the companion's 4 abilities (cooldown left as a number on the icon,
  greyed with the reason).
