# Kit de agente, entrega 1: base, `find`, `api` y `doctor`

**Objetivo:** cualquier juego con Nucleus instalado encuentra la pieza correcta y diagnostica su entorno
con una orden. **Diseño:** [agent-kit](../specs/2026-12-27-agent-kit-design.md). Cada entrega
posterior tendrá su propio plan.

## Restricciones globales

- Nucleus se instala como hoy: ZIP, copia de la carpeta y panel Manage. Sin Python, funciona igual.
- `addons/nucleus/agent` queda tras `.gdignore`, no se exporta y no lo cita ningún código del addon.
- Python 3.11 o posterior, solo biblioteca estándar; sin red, sin `shell=True`, con tiempo límite.
- Salida: primera línea `PASS`, `FAIL` o `ERROR`; 40 líneas como máximo; códigos 0, 1 y 2.
- Ninguna declaración pública cambia. Las 110 suites siguen pasando. Sin commit ni push sin permiso.

## Casos que el diseño implica y que tienen prueba propia

1. Usar el kit y actualizar después el addon: no deja `__pycache__` que lo bloquee.
2. Perfil 2D instalado: `find` no propone clases 3D ausentes.
3. Consulta sin pieza (`card deck`): lo dice, no rellena.
4. Godot ausente o de otra versión: `doctor` falla con el arreglo, sin traza de Python.
5. Consola de Windows sin UTF-8: tildes y eñes no rompen la salida.

## Tareas

### 1. Lector de clases compartido

Crear `agent/kit/surface.py`; modificar `tools/development/nucleus_dev.py`.
Produce `parse(text: str) -> ClassInfo | None` (`name`, `base`, `doc`, `members: dict[str, str]`) e
`installed(addon: Path) -> dict[str, ClassInfo]`.

- [x] `api --check` sigue pasando: `docs/api_surface.json` no cambia ni un byte.

### 2. Informe, proyecto y motor

Crear `kit/report.py` (`Report(status, summary, lines, data)`, `render(as_json) -> str`, `code`),
`kit/project.py` (`Project.locate()`, `engine_setting`) y `kit/engine.py` (`locate(project, environ)`,
`version(path)`), más `nucleus.py`, que descubre `commands/*.py`.

- [x] Orden de búsqueda del motor: `GODOT`, `agent.toml`, `PATH`.
- [x] Más de 40 líneas se recortan y se avisa; un `agent.toml` roto da código 2.

### 3. `find`

Crear `kit/index.py` (`search(query, limit=5) -> list[Hit]`), `data/synonyms.json`,
`scripts/ci/build_agent_routes.py` y su resultado `data/routes.json`.

- [ ] Banco reservado: 90 % entre las 5 primeras. Queda en 5 de 7; menos de 4 KB, sí.

### 4. `api` y `doctor`

- [x] `api NucleusCooldown` muestra base, exports, señales, métodos y un uso del juego.
- [x] `doctor` cubre Python, integridad, aislamiento, Godot, autoloads, plugin, pantalla y exportación de pruebas.

### 5. Empaquetado e instalación

Modificar `build_addon_manifest.py`, `static_checks.py`, `check_addon_installation.py`,
`check_addon_management.py` y el flujo de CI.

- [x] Instalar el ZIP en un proyecto existente, usar el kit, cambiar de perfil y actualizar: todo pasa.
- [x] El paquete exportado con `all_resources` no contiene `agent/`.

### 6. Reglas y guías

`AGENTS.md`, `docs/guides/agent_kit.md`, plantilla del juego, instalación y versión `0.42.0-dev.1`.
