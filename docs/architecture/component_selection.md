# Godot, Nucleus or the game

```text
What the player or the designer wants
  ├─ Godot has it: input, physics, navigation, animation, multiplayer, UndoRedo → use it
  ├─ Nucleus has it → read its contract and tests, compose it
  ├─ It belongs to this game: balance, quests, art, puzzles → keep it in the game
  └─ Two different uses need it → a small optional piece of Nucleus
```

| Who | Decides |
| --- | --- |
| Godot | Collisions, animation, paths, drawing, transport |
| Nucleus | Reusable state, its life and its limits |
| The game | Damage, progress, tactics, look, what is allowed |
| The server | What is true and who sees it |

## Before adding a piece

1. Which two different uses need the same mechanism?
2. Who owns state, time, thread, authority and life?
3. Which part of Godot does it keep?
4. What stays out, for the game?
5. Which test and which real scene prove it?
6. Does it break something that a game already uses?
7. With which words would an agent look for it? Those go in `use_case_registry.json`.

Say no if it adds coupling, repeats the engine, works in the background without being asked or needs
a global manager. Where each piece goes is in [layers](layers.md).

## What it does not have on purpose

Quests, visual dialogue trees, crafting, balance, an MMO server, an ocean renderer, a physics engine
or a service locator. The registry guides a search; do not build classes from it.
