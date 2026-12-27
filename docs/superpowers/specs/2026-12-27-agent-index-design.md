# Que los agentes usen Nucleus: diseño

Fecha: 2026-12-27. Estado: **aprobado, construido y probado con agentes**.

## 1. Para qué

Que un agente que trabaja en un juego con Nucleus sepa qué hay hecho y lo use, en vez de programar otra vez algo peor.
Hoy el addon instalado solo trae un README sobre instalar y actualizar; las guías y el buscador se quedan en el
repositorio de Nucleus.

**Lo observado** el 27 de diciembre:

- The Night Samaritan y Long Descent piden «busca ahí si ya existe» y usan 17 y 32 clases de Nucleus. `emoji-arena`
  obliga a consultar el buscador y usa unas 80. También es más grande: es un indicio, no una prueba.
- The Night Samaritan escribe letra a letra por su cuenta, y existe `NucleusUITypewriter`.
- El buscador lleva «enemy hears noises» a combate, y no encuentra nada para «guardar partida».

**Conseguido cuando** un agente que recibe una tarea normal, sin que se le nombre Nucleus, encuentra la pieza y la
conecta. Se mide como dice la sección 7.

**No es objetivo:** crear juegos, plantillas o kits; detectar duplicados en el código (queda para después); un MCP;
cambiar los tres juegos.

**Sería un fracaso** que el agente metiera Nucleus donde no hace falta, que leer el índice costara más que la tarea, o
que el índice mintiera porque nadie lo actualizó.

## 2. Lo que recibe el agente

```text
AGENTS.md del juego          unas líneas: mira el índice antes de crear un sistema
   └─► addons/nucleus/AGENTS.md         el índice: necesidad → clases → carpeta
          └─► addons/nucleus/agents/*.md     ejemplos mínimos por área
                 └─► el propio script        sus comentarios documentan cada propiedad
```

Cada nivel se abre solo si hace falta. Son archivos de texto: sirven para cualquier agente y Godot no los exporta.

### El índice: `addons/nucleus/AGENTS.md`

Primero, las reglas en pocas líneas:

1. Si Godot ya lo hace solo, usa Godot.
2. Si está en el índice, abre el script, lee sus comentarios y compón con él.
3. Si no encaja, prográmalo en el juego y di en una línea por qué.
4. En un juego, no edites `addons/nucleus/`. En el repositorio de Nucleus manda el `AGENTS.md` de la raíz. No pongas dos
   dueños al mismo dato.
5. Si falta un archivo del índice, este proyecto lo quitó con el perfil 2D o 3D.

Después, una fila por necesidad, agrupadas por área:

| Necesitas | Usa | Está en | Lo pone el juego |
| --- | --- | --- | --- |
| Enemigos que notan, oyen y buscan · *Stealth enemies* | `NucleusPerception`, `NucleusNoiseEmitter` | `components/gameplay/perception` | Movimiento y ataques |
| Texto letra a letra · *Typewriter text* | `NucleusUITypewriter` | `components/ui/text` | El texto |

En español e inglés, porque el agente busca con las palabras de quien le escribe. Límite: 200 líneas y 30 KB. Una
revisión falla si se pasa, para que siga siendo barato leerlo entero.

### Los ejemplos: `addons/nucleus/agents/`

Un archivo por área: `core.md`, `gameplay.md`, `ui.md`, `world.md` y `modules.md`. Cada ejemplo trae el árbol de nodos
y el código mínimo. En esta entrega, los 20 sistemas que más se reinventan:

guardar, ajustes, sonido y música, cambio de escena, entrada y mandos, movimiento 2D, movimiento 3D, cámara y temblor,
vida y daño, interactuar, elegir objetivo, percepción, diálogos, reutilizar objetos, enfriamientos, máquina de estados,
inventario, botín, texto letra a letra, y pantallas y foco de menús.

Las demás necesidades salen en el índice sin ejemplo: sus scripts ya están comentados, 574 de 575 clases públicas.

### Las líneas en el juego

En inglés y entre marcas, para poder actualizarlas sin tocar nada más:

```text
<!-- nucleus:begin -->
## Nucleus

This project has the Nucleus addon. Before you write a system (saving, settings, audio, input,
camera, movement, damage, UI, AI, dialogue, pooling...), read `addons/nucleus/AGENTS.md`: it lists
what already exists. Use it when it fits. If it does not, say why in one line and write your own in
the game. Never edit `addons/nucleus/`.
<!-- nucleus:end -->
```

## 3. Enfoques

| Enfoque | A favor | En contra |
| --- | --- | --- |
| **1. El addon se explica solo (elegido)** | Sirve para cualquier agente; no se instala nada | Un agente puede ignorarlo |
| 2. Además, detector de duplicados | Atrapa lo que se ignore | Avisos falsos; reglas que mantener |
| 3. MCP | Consulta directa | Instalación aparte; solo algunos agentes |

El usuario eligió el 1. El 2 queda para después, con reglas sacadas de duplicados reales.

## 4. El botón

En el panel de Nucleus, un apartado **AI agents** con el estado (sin poner, al día, antiguo) y dos botones: poner o
actualizar, y quitar. Antes de escribir enseña qué archivos cambia y el texto exacto, y pide confirmación.

- `AGENTS.md`: se crea si no existe; si existe, solo cambia lo que hay entre las marcas o lo añade al final.
- `CLAUDE.md`: Claude Code lee ese archivo. Si ya importa `@AGENTS.md`, no se toca. Si existe sin importarlo, recibe el
  mismo bloque. Si no existe, se crea con `@AGENTS.md`.
- Se respetan los finales de línea y el resto del texto, byte a byte.
- Marcas rotas o repetidas: no escribe nada y lo dice.
- Al quitar, un archivo que creó el botón y sigue igual se borra; cualquier otro conserva su contenido.
- Nunca lo hace solo: ni al activar el addon ni al actualizarlo.

La lógica va en `addons/nucleus/editor/agents/agent_instructions.gd`, separada del panel para probarla sin ventana.

## 5. Una sola fuente

El índice se genera; no se edita a mano. La fuente es `docs/use_case_registry.json`, que ya tiene 85 necesidades. Cada
una gana:

- `classes`: las clases por las que se empieza, normalmente de una a cuatro.
- `need_es`: la necesidad en español. Lo que queda para el juego va solo en inglés.
- `missing`, aparte de los casos: lo que Nucleus no tiene, para no buscarlo.
- `words`: otras palabras con las que se pide, en los dos idiomas. Solo las usa el buscador.

`scripts/ci/build_agent_index.py` escribe el índice, y su `--check` falla si:

- el índice no coincide con el registro;
- una clase citada no existe;
- una carpeta con clases públicas no aparece en ninguna necesidad, para que un sistema nuevo no quede escondido;
- se pasa el límite de tamaño, o falta uno de los textos en español.

El buscador `nucleus_dev.py context` usará también esos campos y pondrá primero la necesidad que mejor encaje.

## 6. Decisiones menores tomadas

- **Los ejemplos se compilan en las pruebas.** Se extraen de los `.md` y Godot los carga: uno que use un nombre que ya no
  existe falla. Eso no demuestra que hagan lo que dicen; para eso se escriben a partir de las pruebas existentes.
- **Las guías largas no se meten en el addon.** El índice remite a los scripts, que siempre son de la versión instalada.
- **El índice es igual en los perfiles 2D y 3D**, con el aviso de la regla 5. Hacer tres versiones no compensa.
- **El README del addon** dirá en una línea que existe el índice.

## 7. Pruebas

Sin ventana:

1. Generador: cada fallo de la sección 5, provocado.
2. Botón: sin archivos, con archivos, `CRLF`, `CLAUDE.md` con y sin importación, actualizar, quitar y marcas rotas.
3. Ejemplos: los 20 compilan.
4. Buscador: 20 frases en español e inglés dan primero la necesidad correcta, entre ellas las tres que hoy fallan.
5. Suite completa, revisiones del proyecto e instalación del addon.

**Con agentes de verdad.** Seis tareas que no nombran Nucleus, cada una en dos copias temporales del mismo juego
pequeño: una con el bloque y el índice, y otra sin ellos. Cinco tienen pieza en Nucleus: guardar el progreso, temblor al
recibir daño, un enemigo que te oye, texto letra a letra y un menú de volumen. La sexta no la tiene, y sirve para ver
que no la fuerza. Se cuenta si usa la pieza, si queda conectada y cuánto texto lee.

- **Vale** si reutiliza en al menos 4 de 5 con índice, más que sin él, y no fuerza la sexta.
- Son 12 encargos a agentes: gastan bastante uso. **Se pedirá permiso antes de lanzarlos.**
- Con una repetición por tarea es una señal, no una estadística, y así se contará.

**Resultado (2026-12-27).** No cumple el criterio completo: el índice no aumentó la reutilización.

| | Con índice | Sin índice |
| --- | --- | --- |
| Reutilizan Nucleus | 5 de 5 | 5 de 5 |
| Misión, que Nucleus no tiene | no la fuerza | no la fuerza |
| Tokens en total | 602.000 | 617.000 |

El juego era muy pequeño y el addon quedaba a la vista (Autoloads y carpeta), así que los agentes lo encontraron solos.
Las instrucciones se dieron en el encargo, y solo hubo un intento por caso. No dice qué pasa en un juego grande.

## 8. Entrega

Una rama con registro completo, índice, ejemplos, botón, buscador y pruebas. Los juegos no se tocan: recibirán el índice
al actualizar Nucleus, y el bloque cuando se pulse el botón.
