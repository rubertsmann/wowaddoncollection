# /ggd lane probe results (dev client, 2026-11-28 12:16 and 12:17, two runs)

Source: debug lines `devProbe.lane` in the dev SavedVariables file, plus the user's description of the window.

| Line | Result | Meaning |
|---|---|---|
| L1 texture | 4/4 (SetVertexOffset, SetTexCoord, SetRotation, SetGradient) | trapezoid strips possible |
| L1 frame | 3/3 (SetClipsChildren, EnableKeyboard, SetPropagateKeyboardInput); Screenshot true | clipping, keys, capture |
| L1 model | 6/6 (FreezeAnimation, SetPaused, SetAnimation, SetKeepModelOnHide, SetCamDistanceScale, SetViewTranslation) | sprite capture possible |
| L1 scene | 13/13 (camera position/orientation/FOV/clips, Project3DPointTo2D, light, fog, view insets) | full 3D scene |
| L1 actor | 15/15 (SetModelByCreatureDisplayID/Unit/FileID/Path, position, scale, yaw/pitch/roll, animation, alpha, bounding box, ...) | |
| L2 | 48 strips, corner offsets on; user: "a bending waving road" | strip track works (A) |
| L3 | 3 actors, every call ok; user: "tauren walking to me" | ModelScene with depth works (B) |
| L3 | `Project3DPointTo2D(6, 0, 0) -> 115.7, 165.1` | scene and strip projection can be aligned |
| L3 | companion display 0; user: "multiple tauren, no companion" | companions have no display id (see below) |
| L4 | FreezeAnimation(run, 0, 200) ok; user: "still standing" | a pose can be held: in-game sprite capture works |
| L5 | fps idle 42 / running 48; idle 36 / running 44; slowest frame 21 / 49 ms; draw 0.52 / 0.56 ms per frame | cost is negligible |

## Display ids
`PlayerModel:GetDisplayInfo()` returns 0 for every unit on Forever (journal `found.display`: api=true display=0 on all
nameplates), so stored companions have `disp = 0` and an actor cannot use `SetModelByCreatureDisplayID`. Probe L6 tries
npc -> hidden `PlayerModel:SetCreature` -> `GetModelFileID` -> `actor:SetModelByFileID` (colour variant may be lost).
Fallback that is already proven: the runner stays at one depth, so it can be a `PlayerModel` frame laid over the scene
(as in Companion Dash).

## L6: companion as a model frame over the scene (2026-11-28, user report)
- Model file id on an actor: loads, but untextured ("unmeshed"): creature skins come from the display entry, which is
  not available here. Not usable for creatures.
- Companion Dash path (`CompanionModel.Create/Load/Play`, `SetCreature(npc)`), placed with `Project3DPointTo2D` (divided by
  the scene's effective scale, 0.89 here) and sized by depth: "the model is visible textured", the box "scales" as it comes
  closer. Works.
- Layering: a model frame draws over the whole ModelScene and every texture below its frame level ("on top of most
  things"). Depth order between model frames, and against scene actors, is not automatic: frame levels by depth
  (far = low) are needed, and an actor can never be drawn in front of a model frame.
