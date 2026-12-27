# Agent Index Implementation Plan

> **For agentic workers:** execute in this session, task by task, tests first.

**Goal:** An agent in a game with Nucleus finds the existing piece before writing its own.

**Architecture:** `docs/use_case_registry.json` is the only source. A builder writes `addons/nucleus/AGENTS.md`; the
examples in `addons/nucleus/agents/` are written by hand and compiled by a suite; an editor class writes the block.

**Tech Stack:** Python 3 standard library, Godot 4.8, typed GDScript.

**Spec:** [2026-12-27-agent-index-design.md](../specs/2026-12-27-agent-index-design.md)

## Global Constraints

- Index: at most 200 lines and 30 KB. Needs in Spanish and English.
- The button writes only after confirmation, only `AGENTS.md` and `CLAUDE.md` of the project root.
- No games touched. No agents launched without permission.

## Review Focus

- `AGENTS.md` in CRLF or without a final newline keeps every byte outside the block (Task 4).
- A block with broken or repeated marks is refused, never repaired by guess (Task 4).
- A new system without a route fails the check (Task 1).
- An example that names something removed fails (Task 3).

## Tasks

- [x] **1. Registry and index.** Fields `classes`, `need_es`, `words`, and the list `missing`;
  `scripts/ci/build_agent_index.py [--check]`; test `scripts/ci/test_agent_index.py`.
- [x] **2. Search.** `nucleus_dev.py context` ranks cases by all their words; 20 phrases in the same test file.
- [x] **3. Examples.** `agents/{core,gameplay,ui,world,modules}.md`; `tests/headless/agent_examples_test.gd`.
- [x] **4. Button.** `editor/agents/agent_instructions.gd`, section in `package_dock.gd`;
  `tests/headless/agent_instructions_test.gd`.
- [x] **5. Verify.** CI, inventories, full suite, installation. Then ask before the trial with agents.
