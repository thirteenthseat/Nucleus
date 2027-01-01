# Runtime placement lab

Open `placement_lab.tscn` and press F6. It tries `NucleusPlacementSession3D`; the contract is
[runtime placement](../../docs/components/runtime_placement_3d.md). Camera, selection, catalog, world
document and deletion belong to the lab, not to Nucleus.

| Control | Does |
| --- | --- |
| `1`–`6` | House, fence, column, platform, box, totem with a centred pivot |
| Left click | Place the preview, or select a piece. Amber: still checking; green: valid; red: rejected |
| `F` | Straight chain: start, end |
| `C` | Curved chain: left starts and places, right adds a point, Backspace removes the last one |
| `P` | Brush: hold and drag on the ground. One undo for the whole stroke |
| `Q` / `R`, `T` | Rotate; switch between steps and continuous |
| `V` / `X` | Next or previous roof of the house |
| `G` | Grid of the session |
| `E`, `Delete`, `Esc` | Edit the selection, delete it, cancel |
| `Ctrl`+click, `Shift`+drag, `Ctrl+A` | Select several, by rectangle, all |
| `Ctrl+Z`, `Ctrl+Y`, `Ctrl+C`, `Ctrl+V`, `Ctrl+D` | Undo, redo, copy, paste, duplicate |
| `Ctrl+S`, `Ctrl+O`, `Ctrl+N` | Save, load or empty one of three worlds |
| Right drag, wheel, middle drag or WASD | Orbit (with `Alt` in a curve), zoom, move the camera |
| `H` / `J` / `K` | Look at the 18° slope, the flat ground, the 43° slope |

`placement_lab_smoke.gd` checks it without hands. Limits: pieces are rigid and do not bend to the
ground or the curve, groups that rest on each other inside the selection are rejected, the brush only
paints the ground and never erases, and the file of the world is not a save format of Nucleus.
