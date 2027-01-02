# Documentation of Nucleus

One contract for each area, and a quickstart only where it teaches something the contract does not.
The source and its comments win over any document.

## Find what you need

1. In a game: [`addons/nucleus/AGENTS.md`](../addons/nucleus/AGENTS.md), the index that travels with
   the addon, by need and with the classes.
2. By problem: the [use-case catalog](guides/use_case_catalog.md). Each row links its contract and
   says what stays in the game.
3. By name: `python tools/development/nucleus_dev.py context "<class or words>"`.

| Question | Read |
| --- | --- |
| Godot, Nucleus or the game? | [component selection](architecture/component_selection.md) |
| What may each part know? How does a game change Nucleus? | [layers](architecture/layers.md) |
| How do several pieces go together? | [recipes](guides/composition_recipes.md), [composed scenes](guides/composition_acceptance.md) |
| What has really been proven? | [maturity](architecture/maturity.md) |
| Something does not work | [troubleshooting](guides/troubleshooting.md) |
| Which scene shows it? | [labs](guides/lab_guide.md) |

## Use it in a game

[Install](guides/installation.md) · [profiles, updates and backups](guides/addon_management.md) ·
[migrate](guides/addon_migration.md) · [project settings](guides/project_configuration.md) ·
[Godot 4.8](guides/godot_4_8.md) · [protect a release](guides/game_protection_quickstart.md)

## Quickstarts

| Area | Guides |
| --- | --- |
| Services | [audio](guides/audio_quickstart.md), [save](guides/save_quickstart.md), [scene changes](guides/scene_flow_quickstart.md), [localization](guides/localization_quickstart.md) and [its files](guides/localization_workflow.md), [screenshots](guides/screenshot_capture_quickstart.md) |
| Characters | [third person](guides/third_person_quickstart.md), [animation](guides/animation_integration_quickstart.md), [shared clips, feet, hands, head and finish](components/skeletal_animation.md), [camera feel](guides/camera_game_feel_quickstart.md), [ragdoll](guides/ragdoll_authoring_quickstart.md), [AI](guides/ai_navigation_quickstart.md) |
| Rules | [actions, attributes, status](guides/actions_attributes_status_quickstart.md), [turns](guides/turns_composition_quickstart.md), [inventory](guides/inventory_equipment_quickstart.md), [loot](guides/loot_quickstart.md) |
| UI and players | [bindings](guides/ui_runtime_bindings_quickstart.md), [local multiplayer](guides/local_multiplayer_quickstart.md), [mobile](guides/mobile_quickstart.md) |
| World | [terrain](guides/terrain_generation_quickstart.md), [scatter](guides/scatter_generation_quickstart.md), [decals](guides/smart_decals_quickstart.md) |
| Online and release | [networking](guides/networking_quickstart.md), [replication](guides/online_replication_quickstart.md), [platforms](guides/platform_services_quickstart.md), [content packs](guides/content_packs_quickstart.md) |
| Development | [commands](guides/custom_development_commands_tutorial.md), [runtime cost](guides/runtime_optimization_quickstart.md), [tests and pictures](modules/testing.md) |

## Change Nucleus

[`AGENTS.md`](../AGENTS.md) first, then the [detailed contract](guides/agent_development_contract.md),
[tools](guides/agent_workflow.md), [validation](guides/validation_ci_quickstart.md),
[compatibility](policies/api_stability.md), [Godot version](policies/godot_compatibility.md) and
[releases](guides/releasing.md).

## Where a document goes

| What | Where |
| --- | --- |
| What a piece does, its limits and its wiring | `components/` or `modules/`, one file for each area |
| A setup that does not fit there | `guides/*_quickstart.md` |
| A need and its owner | `use_case_registry.json`; the catalog and the index come from it |
| Plans, designs, history of changes | Not here: commits and pull requests |

English, short, present tense, no "added in". `documentation_audit.py` fails with a broken link, a
document nobody links or a subsystem without one.
