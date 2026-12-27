## Where things are

| To change | Look at |
| --- | --- |
| Waves | `game/arena/waves.tres` |
| An enemy, or a new one | One file in `game/enemies/data/`, called like its id, and a wave that asks for it |
| Rules: shots, contacts, victory, defeat | `game/arena/arena.gd`, the only owner of a run |
| Points and the saved record | `game/score/` |
| Pause, settings and result | `game/arena/arena_menus.gd`, `game/ui/` |
| A preference | A row in `game/ui/settings_screen.tscn`: `NucleusUISettingStepper` with its setting |
| Texts | English in place, Spanish in `game/text/es.po`. `menus_test.gd` finds what is missing |
| Going from one scene to another | `game/stages.gd` |
| Whether it is fair | `nucleus.py sim arena --games 50`: `careful` should win often and `still` rarely |
