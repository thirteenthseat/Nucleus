# What Nucleus uses of Godot 4.8

| Feature | In Nucleus | Checked |
| --- | --- | --- |
| `Trail3D` | `NucleusTrailBinding3D` shortens it with reduced motion and wipes it on pool reuse and teleports | Headless suite, and pictures with the Compatibility renderer |
| `FuzzySearch` | The development command palette forgives missing or swapped letters | Headless suite |
| Screen readers on Android and iOS | `NucleusUISettingStepper` says the preference and its value; `NucleusUIInputPromptLine` says the text it draws | Names only. **Not tried with a real reader** |
| Pads ignored without focus | New games set it on purpose, and simulated pads still reach a walkthrough | Linux, virtual display |
| Texture streaming | Left to the project | **Not measured**: it needs a real graphics card |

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
Turn it on in **Project Settings > Rendering > Textures > Streaming**, and compare the same scene
with `bench --save` before and after on the weakest computer that you support. Nucleus adds no
preference for it: it is a decision of the project, and players cannot judge it.
