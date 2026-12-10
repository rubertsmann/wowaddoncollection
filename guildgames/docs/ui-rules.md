# UI rules

Clean UI is a priority: a screen that overlaps, crowds or explains itself in sentences is a bug, not a polish item.
Every new frame follows these rules; the spec of a feature with UI names how it meets them (the "UI layout" line of the
cross-cutting checklist).

## 1. Nothing overlaps, not even a little

- Every frame's layout comes from a pure function (`UI.Layout`, `DuelView.Layout`, ...) that returns named rectangles
  `{ name, left, right, top, bottom }` for every control, text box, icon row and model area. Code places the widgets
  from these rectangles only; no hand-tuned `SetPoint` offsets beside the layout.
- A test (as `tests/test_load.lua` "the window layout has no overlapping controls") checks for every layout and every
  state it has (fewest and most entries: 1 and 6 fighters, 0 and 4 moves, no items, longest list):
  - every rectangle lies inside its frame, with at least 4 px to the frame edge;
  - no two rectangles of one layer intersect, and neighbours keep at least 2 px between them;
  - layers are explicit (scene, HUD, menu, modal): only a higher layer may cover a lower one, and only on purpose
    (a modal over the panel, effects in the scene layer, never over the HUD).
- Text never sizes the layout. Each text box has a fixed rectangle, one line (`SetWordWrap(false)`), and is truncated
  with "..." when it does not fit; the full text is in the tooltip. Long names (nicknames, species, German strings)
  are the test case, not the exception.
- In-game check per frame: UI scale 1.0 and the smallest scale the addon allows, the German client (or the longest
  deDE strings), every state of the frame. A screenshot per state goes to the feature's `evidence/`.

## 2. Icons first, text in tooltips

- A state, a reason, a count or a category is an icon (with a badge number where needed), not a sentence:
  greyed reasons are small badges on the control, results are one big icon with at most one word, element and rarity
  are an icon and a border colour, a countdown is a ring or a clock icon with "5h 12m".
- Every icon has a tooltip with the full explanation (title + one or two lines). The tooltip is the place for text.
- Text stays visible where a misclick costs something that cannot be undone (forfeit, forget a move, spend a
  legendary book) and in journal/chat lines.
- Icon paths must exist in WoW Forever: list new ones in the feature's verify.md for an in-game check; a missing icon
  falls back to the question mark icon, never to an empty square.

## 3. Motion

- Effects (particles, flashes, rings) are drawn in the scene layer of their frame, clipped to the scene rectangle,
  and never cover bars, menus, banners or tooltips.
- Helpers from `UI/Animate.lua` only (Burst, Ring, Flash, FloatText, Shake, Glow, Pulse, Tween, Clash); 3D poses
  through `UI/ModelView.lua`.
- Particle textures come from a pool with a fixed budget per frame; a burst that would exceed it is cut, not queued.
