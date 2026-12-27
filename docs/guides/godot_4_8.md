# What Nucleus uses of Godot 4.8

| Feature | In Nucleus | Checked |
| --- | --- | --- |
| `Trail3D` | `NucleusTrailBinding3D` shortens it with reduced motion and wipes it on pool reuse and teleports | Headless suite, and pictures with the Compatibility renderer |
| `FuzzySearch` | The development command palette forgives missing or swapped letters | Headless suite |
| Screen readers on Android and iOS | `NucleusUISettingStepper` says the preference and its value; `NucleusUIInputPromptLine` says the text it draws | Names only. **Not tried with a real reader** |
| Texture streaming | Left to the project | Measured on one integrated card, see below |

## Trails

`Trail3D` draws; the binding connects it to the life of what it follows.

```gdscript
# Under the Trail3D of a pooled projectile, with `poolable` assigned: nothing else to do.
# A weapon: `starts_emitting` off, and one call at each end of the swing.
binding.begin()
binding.end()
# After moving something at once:
binding.teleported()
```

## Texture streaming

Godot streams mipmaps by distance in Forward+ and Mobile, not in Compatibility. It is off by default.
It needs two steps, and the first alone changes nothing:

1. Turn it on in **Project Settings > Rendering > Textures > Streaming** and restart.
2. Import each large 3D texture with the **Texture2D Streamed** importer. Textures for 2D and
   interface keep the usual one.

A hall with sixteen 4096 x 4096 textures and a moving camera, at 1280x720 in Forward+ on an Intel
Iris Xe, three runs of each:

| | Video memory | Load |
| --- | --- | --- |
| Off | 262 MB | 207 to 450 ms |
| On | 157 MB | 58 to 88 ms |
| On, with a budget of 64 MB | 136 MB | 39 to 72 ms |

Frame times did not change clearly, and the look of the textures was not compared. It is one
synthetic scene on one computer: measure yours on the weakest one that you support. Nucleus adds
no preference for it: it is a decision of the project, and players cannot judge it.
