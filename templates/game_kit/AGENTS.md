# {{GAME}} — agent entry point

Built with Godot {{GODOT}} and the Nucleus addon. TODO: one sentence that says what the player
does and why it is fun.

**Source of truth:** TODO: link the design document. Never settle an open design question on
your own: implement the smallest version that keeps it open and ask.

## Workspace

| Path | What |
| --- | --- |
| `game/` | Game scenes, scripts and data, by feature (`game/<feature>/`) |
| `assets/` | Production art, sound and fonts |
| `tests/` | Suites, architecture guard and walkthroughs |
| `addons/nucleus/` | Vendored addon, pinned (`addons/nucleus/VERSION`). Read-only |
| `{{NUCLEUS}}` | Nucleus source repository: guides, tools and tests. Read-only from here |

## Start every task with evidence

1. `git status --short`. Keep work that is not yours.
2. Read the design section and the real scene, script and test of the feature. Plans and old
   documents are context, not current behaviour.
3. Before building a mechanism, look for it in Nucleus and in Godot:

   ```bash
   python addons/nucleus/agent/nucleus.py find "<what the game needs>"
   python addons/nucleus/agent/nucleus.py api <Class>
   ```

   Read the guide it names and the class in `addons/nucleus/`; check its real signatures.
   If the engine or the addon misbehave, start with `nucleus.py doctor`.
4. Say in a few lines: goal, who owns the state, what is reused, what is new, how it is checked.

## Architecture

- **One owner for each state.** Rules live in one place; UI and effects read and listen.
- **Players produce intents.** The rules validate them. A pad, a bot and a remote peer enter
  through the same path.
- **Rules own their time and randomness** when the game needs replays, online play or fair
  tests: a seeded `RandomNumberGenerator` and `step(delta)`. Use `manual_clock` and `advance()`
  in `NucleusCooldown` and `NucleusStatusEffectContainer`. Register those folders in
  `RULE_PATHS` of `tests/unit/architecture_test.gd`.
- **Content owns its data.** Never name a character, enemy or level in code: add an exported
  field to its resource or scene and read it. Never change a shared Resource per player.
- **Scenes compose.** Nodes, resources, explicit references and signals. No Autoloads beyond
  the six of Nucleus without approval.

## Nucleus

- Never edit `addons/nucleus/`. Upgrade the whole folder from one commit, `.uid` files included.
  If something is missing, solve it in the game and report it to the Nucleus repository.
- `NucleusSettings` owns window, volume, language and accessibility. The game's own preferences
  go in a catalog named by the project setting `nucleus/settings/game_catalog`.
- `NucleusInput` owns the active device and the bindings. Show keys with
  `NucleusUIInputPromptLine`, never as text. Every action needs a key and a pad button.
- Menus: `NucleusUIScreen`, `NucleusUIScreenStack`, `NucleusUIOptionStepper`. Several players on
  one computer: `NucleusLocalLobby`, `NucleusLocalSeatGuard`. Pixel art:
  `NucleusPixelPerfectScaler`.

## Conventions

- Static typing, tabs, at most 100 columns and 700 lines per script. Files in `snake_case`,
  `class_name` in PascalCase without the `Nucleus` prefix. Player-facing text is localized.
- Never invent a UID: Godot writes them on import. Do not silence warnings to hide a defect.

## Verify and deliver

```bash
python addons/nucleus/agent/nucleus.py check          # errors, warnings and the rules above
python addons/nucleus/agent/nucleus.py test           # what your change may break; --all before a merge
python addons/nucleus/agent/nucleus.py shot           # plays the walkthrough: look at its sheet
python addons/nucleus/agent/nucleus.py sim <script>   # many seeded games, from tests/sim/
python addons/nucleus/agent/nucleus.py bench          # frame times against the ones kept with --save
godot --headless --path . res://tests/test_runner.tscn            # the same suites, without Python
godot --path . res://tests/walkthrough/main_walkthrough.tscn      # -- --out=<folder>
```

- Reproduce a defect in a suite before fixing it. New behaviour extends the closest suite.
- After a visible change, run the walkthrough and look at its pictures. Add the new screen to it.
- A passing suite is not proof of feel, looks, performance or real hardware. Say what was
  checked, how, and what was not.

Do not commit, push or publish unless asked.
