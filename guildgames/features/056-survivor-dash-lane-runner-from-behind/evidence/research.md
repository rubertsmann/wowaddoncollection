# Survivor Dash: UI limits and options (desk research, 2026-11-28)

Client: WoW Forever, interface 16001, modern (retail-style) UI API (`professionshare/docs/api-findings.md`).
Labels: `KNOWN` = already used in this addon on Forever; `DOC` = retail API documentation; `ASSUMED` = to be confirmed by `/ggd lane`.

| Topic | Fact | Label |
|---|---|---|
| Geometry | No custom meshes, shaders or free triangles from Lua. Only textures (rectangles), lines, font strings, model frames. | DOC |
| Custom models | Model frames and ModelScene actors load models from the game archive by file id / display id / unit; addon-shipped model files are not loadable. Custom models only as pre-rendered sprites. | DOC |
| Textures | Addon textures load from the addon folder (power-of-two TGA/BLP); new files need a client restart. | KNOWN |
| Warping | `SetTexCoord` (8 values) picks any quad of the image; `Texture:SetVertexOffset(i, x, y)` moves a corner (trapezoids). Two triangles: one big warped quad shows an affine seam, so the track is many thin strips. | DOC, probe L1/L2 |
| Rotation | `Texture:SetRotation`, Rotation animations. | KNOWN |
| Model frames | `PlayerModel` with `SetDisplayInfo` / `SetCreature`, facing, camera distance, animations. | KNOWN (Companion Dash) |
| 3D scene | `ModelScene` + actors: real 3D positions, camera position/orientation/FOV, `Project3DPointTo2D`. | DOC, probe L1/L3 |
| Sprite capture | `Model:FreezeAnimation(anim, variation, frame)` holds a pose; `Screenshot()` writes the whole screen to the Screenshots folder; an offline script crops and packs a sheet. Alternative: export models from the game files to Blender and render there. | DOC, probe L4 |
| Cost | Lua OnUpdate per frame; a few hundred textures and ~10 model actors expected fine. | ASSUMED, probe L5 |
| Input | `EnableKeyboard` / `SetPropagateKeyboardInput` are blocked in combat. | KNOWN (B003, 0.15.1) |

## Options
- A. Strip track (pseudo-3D road): 40-60 strips, depth per strip, hills by vertical offset, curves by horizontal
  offset, crests hide the track behind them; objects scaled by 1/depth. Jump/roll move the runner vertically at a fixed
  depth: no zoom needed.
- B. A plus `ModelScene` actors for runner and near obstacles with a camera matched to the strip projection.
- C. Fixed steep camera with scrolling textures only (no hills or curves).
Chosen by the user: A + B (pending probe).
