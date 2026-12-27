# Perception Implementation Plan

> **For agentic workers:** execute in this session, task by task, tests first.

**Goal:** Enemies that notice gradually, remember, hear and give up, by composing pieces.

**Architecture:** `NucleusAwareness` holds the rules without nodes. `NucleusPerception` feeds it from the
existing `NucleusTargetingAgent` and from `NucleusNoise`. A provider hands the result to utility AI.

**Tech Stack:** Godot 4.8, typed GDScript, dependency-free headless suites.

**Spec:** [2026-12-27-perception-design.md](../specs/2026-12-27-perception-design.md)

## Global Constraints

- Additive only; `visibility` = 1 changes nothing. No Autoload, no manager, no enemy base class.
- Defaults: notice 0.7, forget 2.2, suspicion 4 s from 0.35, search 15 s.
- Tests run headless: never open a window. Tabs, 100 columns.

## Review Focus

- The target is freed while chased: `get_target()` is null and the search goes on (Task 2).
- No profile assigned: the defaults work, and two enemies never share state (Task 2).
- A listener reacts to `state_changed` with `give_up()`: no further change in that step (Task 1).
- A noise in another viewport's world is not heard (Task 3).
- An enemy leaves and re-enters the tree: it starts calm and hears again (Tasks 2 and 3).

## Tasks

- [x] **1. Rules.** `perception/perception_profile.gd`, `perception/awareness.gd`;
  test `tests/headless/perception_test.gd`.
  `step(delta: float, strength: float)`, `add(amount: float)`, `make_certain()`, `give_up()`, `reset()`,
  `remember(position: Vector3)`, `level`, `state`, `state_changed(current, previous)`.
- [x] **2. Sight.** `perception/perception.gd`, `NucleusTargetable.visibility`;
  test `tests/smoke/perception_smoke.tscn` with real physics, guard in 2D.
  `is_seeing()`, `get_target()`, `get_last_known_position_2d()/_3d()`, `alert_to_2d()/_3d()`.
- [x] **3. Hearing.** `perception/noise.gd`, `perception/noise_emitter.gd`, `NucleusPerception.hear(noise) -> bool`,
  `NucleusNoiseEmitter.make_noise(radius, tags) -> int` (how many heard it); blind creature in 3D in the smoke.
- [x] **4. AI and guide.** `modules/ai/perception_context_provider.gd`, `docs/components/perception.md`, coverage and
  use-case registries, CI smoke.
- [x] **5. Verify.** Inventories, static checks, full headless suite, smokes.
