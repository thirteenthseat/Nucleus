# Kit de agente de Nucleus: diseño

Estado: **aprobado el 27 de diciembre de 2026**. Base: `eca05f0`, Nucleus `0.41.0-dev.1`, Godot `4.8-stable`.

## 1. Para qué

Que un agente de IA tarde menos y acierte más al hacer un juego con Nucleus: que encuentre la pieza
que ya existe, compruebe su trabajo con una orden y no vuelva a montar las mismas herramientas.

**Decidido por el responsable:** kit dentro del addon (opción A), cambio de la regla de `AGENTS.md`, orden de
trabajo propuesto y acción 2D como primera plantilla; después, primera persona 3D y narrativa o turnos.

**Requisito añadido al aprobar:** Nucleus se sigue instalando como addon igual que hoy (ZIP, copia de
`addons/nucleus/` o panel Manage, con sus perfiles, actualización y vuelta atrás). El kit es opcional:
sin Python, el addon funciona igual.

**No es objetivo:** más sistemas de juego, un MCP propio, dependencias de Python, tocar los tres juegos.

**Sería un fracaso** que el kit llegara al juego exportado, bloqueara las actualizaciones del addon
o diera por buena una comprobación que no se ha hecho.

## 2. Punto de partida

Medido sobre los repositorios:

| Dato | Valor |
| --- | --- |
| Suites en Godot 4.8 | 110 suites, 8834 comprobaciones, todas pasan |
| Clases públicas que usan tres juegos reales | 66, 14 y 17 de 558; 77 distintas |
| Juegos cuyas instrucciones citan `nucleus_dev.py` | 1 de 3 |
| Juegos con pruebas, capturas y simulación propias | 3 de 3 |

Prototipo desechable del buscador, con 41 consultas en inglés y español:

| | `context` actual | Prototipo |
| --- | --- | --- |
| La clase esperada aparece | 19 de 41, en cualquier punto de la salida | 38 de 41, entre las 5 primeras |
| Tamaño de la respuesta | 24 a 33 KB de mediana, según el grupo | 1,3 KB como máximo |

Es orientativo: el banco y los sinónimos los escribió la misma mano, así que el acierto está inflado.
El banco definitivo saldrá de tareas reales (sección 9). Sin sinónimos, las consultas en español
fallan casi todas porque el código y las guías están en inglés.

Probado en un proyecto mínimo con Godot 4.8:

- Una carpeta con `.gdignore` ejecuta sus scripts por ruta, ve los `class_name` del juego, captura
  imágenes y **no entra en el paquete exportado**.
- Un script del juego puede heredar de uno de esa carpeta.
- La carpeta `tests/` del juego **sí se exporta** si el preset no la excluye.

## 3. Alternativas

| Enfoque | A favor | En contra |
| --- | --- | --- |
| **Kit en el addon (elegido)** | Llega a cada juego con la misma versión que las clases que describe | Python en desarrollo; más archivos en el addon |
| Kit solo en el repositorio | No cambia ninguna regla | Es lo actual: dos de tres juegos no lo citan |
| MCP como base | Control del juego en vivo | Dependencia externa que ejecuta código con permisos del usuario |

## 4. Arquitectura

```mermaid
flowchart TD
  A[Agente o persona] --> N[nucleus.py]
  N --> C[commands/*.py]
  C --> I[kit/index: clases y rutas]
  C --> F[kit/affected: qué pruebas tocan]
  C --> E[kit/engine: único que lanza Godot]
  C --> R[kit/report: texto corto o JSON]
  E --> G[godot/*.gd]
  G --> J[Escenas y guiones del juego]
```

```text
addons/nucleus/agent/
  .gdignore
  nucleus.py        entrada; descubre los comandos de la carpeta
  commands/         un archivo por comando
  kit/              project, engine, surface, index, affected, report
  godot/            ejecutores GDScript: test, warnings, shot, sim, bench
  data/             synonyms.json (a mano) y routes.json (generado)
templates/game_kit/  pruebas, guarda y AGENTS.md de cualquier juego
templates/starters/
  action_2d/        el juego de la plantilla
```

- **Python 3.11 o posterior, solo biblioteca estándar.** Un comando define `register(parser)` y
  `run(context) -> Report`. No imprime ni lanza procesos: eso es de `report` y `engine`.
- **`engine` es el adapter de Godot:** localiza el ejecutable, aplica tiempo límite, aísla los datos
  de usuario y convierte la salida en resultados. Orden de búsqueda: variable `GODOT`, `agent.toml`, `PATH`.
- **Las clases se leen del código instalado**, no de un índice copiado: `find` nunca propone una clase
  que ese perfil 2D o 3D no tenga. `routes.json` se genera de los registros actuales y CI detecta si caduca.
- **`agent.toml`**, opcional y propiedad del juego: ruta del motor, carpetas de código y de pruebas,
  ejecutor de pruebas propio, guiones y escenas de benchmark.
- Las plantillas se quedan en el repositorio: copiarlas a cada juego solo añadiría peso.

**Próxima ampliación probable:** un comando `export` sería un archivo en `commands/`; una plantilla de
cartas, una carpeta en `starters/`. En ambos casos no se toca ningún archivo existente del kit, salvo
el inventario generado.

## 5. Comandos

`python addons/nucleus/agent/nucleus.py <comando>`

| Comando | Qué hace |
| --- | --- |
| `find "<necesidad>"` | Hasta 5 piezas: clase, archivo, para qué sirve y qué pone el juego |
| `api <Clase>` | Firmas públicas, señales, exports, clase base y un uso real si lo hay |
| `check` | Importa, compila todo, lista avisos y pasa las reglas de arquitectura y de contenido |
| `test` | Suites cercanas al cambio, más las que fallaron; `--all` para todas, en paralelo |
| `shot <guion>` | Juega el guion y reúne las imágenes en una hoja montada por Godot |
| `sim <guion>` | N partidas con semilla; tabla de medias y extremos; comprueba que la semilla se repite |
| `bench <escena>` | Tiempos de fotograma y memoria, comparados con una base guardada |
| `doctor` | Python, Godot, integridad del addon, autoloads y pantalla, con el arreglo de cada fallo |
| `new <carpeta> --template action_2d` | Proyecto jugable; solo desde el repositorio de Nucleus |

**Contrato de salida**, igual en todos:

- Primera línea `PASS`, `FAIL` o `ERROR` con el resumen. Como mucho 40 líneas; el registro completo va a
  `.nucleus/agent/` y se indica su ruta. `--json` da lo mismo con esquema versionado.
- Código 0 si pasa, 1 si falla, 2 si no se pudo comprobar. **Lo no comprobado nunca sale como `PASS`.**
- Un `SCRIPT ERROR` es un fallo aunque ninguna comprobación lo detecte.
- Sin un resultado claro, `find` falla, lo dice y cita aparte lo que solo encaja en parte.
- `shot` sin pantalla usa `xvfb-run` si está; si no, código 2. `bench` con renderizado por software se
  marca como no representativo.

**Guiones del juego**, sin dependencia obligatoria:

- `sim` carga un script con `play(seed: int, strategy: StringName) -> Dictionary` y
  `strategies() -> Array[StringName]`.
- `shot` acepta los recorridos que heredan del `walkthrough.gd` actual.

## 6. De dónde sale cada pieza

No se parte de cero. Se generaliza lo que ya funciona, quitando nombres y rutas de cada juego:

| Pieza | Origen |
| --- | --- |
| Pruebas afectadas, reparto en paralelo y avisos del compilador | Juego A |
| Simulación con estrategias y prueba de determinismo | Juego B |
| Hoja de capturas | Juegos B y C, sin `ffmpeg` |
| Arranque, tirones y memoria | Juego C |
| Guardas de arquitectura y recorrido con mando | `templates/game_kit` |

Los tres juegos son repositorios privados y Nucleus es público con licencia MIT: solo pasa
la mecánica de las herramientas, nunca contenido, textos ni reglas de esos juegos.

## 7. Plantilla de acción 2D

Una arena vista desde arriba que se juega entera en unos dos minutos: moverse, atacar, aguantar tres
oleadas, ganar o perder y guardar la mejor marca. Formas propias dibujadas por código, sin assets.

| Parte | Pieza de Nucleus |
| --- | --- |
| Movimiento y entrada | `NucleusTopDownMotor2D`, `NucleusMotionInput` |
| Vida y golpes | `NucleusValuePool`, `NucleusDamageReceiver`, `NucleusHitbox2D`, `NucleusHurtbox2D` |
| Oleadas | `NucleusEncounterDirector`, `NucleusEncounterWave`, `NucleusSpawnPlacement2D` |
| Menú, pausa y ajustes | `NucleusUIScreenStack`, `NucleusUIScreen`, `NucleusUIOptionStepper`, `NucleusUIInputPromptLine` |
| Respuesta visual | `NucleusCameraFeedback2D` y `NucleusFloatingTextPresenter2D`, según `NucleusMotionPolicy` |

- **Las reglas no dependen de escenas ni del reloj del motor:** semilla y `step(delta)`. La vista solo lee.
  Así `sim` puede jugar partidas sin ventana.
- **Un enemigo nuevo es un `.tres`.** Una prueba recorre la carpeta y avisa de lo que falte.
- Estados cubiertos: título, partida, pausa, victoria, derrota, primera vez sin marca y fallo al guardar.
- Accesible de serie: teclado y mando, foco visible, español e inglés, movimiento reducido y ningún
  aviso que dependa solo del color.
- El preset de exportación excluye `tests/*`.
- Límite: 700 líneas de GDScript propias entre `_shared` y `action_2d`, sin contar pruebas. Si no cabe,
  se recorta la plantilla.

`install_game_kit.py` sigue funcionando y pasa a usar `_shared`, para no mantener dos copias.

## 8. Godot 4.8

| Novedad | Decisión |
| --- | --- |
| `Trail3D` | Perfil de estela y efecto de acción que respetan la calidad gráfica y el movimiento reducido |
| `FuzzySearch` | Búsqueda aproximada en la consola de desarrollo. El CLI no lo usa: arrancar Godot sería más lento |
| Streaming de texturas | Ajuste opcional, solo en Forward+ y Mobile, desactivado hasta medirlo en GPU real |
| Lector de pantalla en Android e iOS | Nombres accesibles en los controles de Nucleus; probarlo en un móvil queda pendiente |
| Mando ignorado sin foco en proyectos nuevos | Comprobar que `shot` sigue recibiendo el mando simulado; la plantilla fija el ajuste de forma explícita |

`AGENTS.md` pide dos escenarios independientes para cada pieza compartida. El perfil de estela llevará
un proyectil y un arma; si no aporta más que el nodo nativo, se queda en guía.

## 9. Cómo sabremos si funciona

Tres tareas desde el mismo commit y con la misma aceptación, antes y después del kit:

1. Crear una arena 2D jugable desde un proyecto vacío.
2. Añadir a un juego un enemigo con comportamiento propio, prueba y captura.
3. Añadir a la pausa un ajuste que se guarde y se aplique.

Se anotan minutos, correcciones, regresiones, API inventadas, cambios fuera de alcance y si salió a la
primera, con el `evaluate` existente. Con una pasada por tarea la muestra es pequeña: orienta, no demuestra.
Las consultas que hagan los agentes en la primera ronda forman el banco de `find`, y una parte se reserva
sin mirarla al ajustar los sinónimos.

### Medición inicial (27 de diciembre)

| Tarea | Minutos | Correcciones | API equivocadas | Pruebas al terminar |
| --- | --- | --- | --- | --- |
| Arena desde cero | 7,9 | 3 | 3 | 118 comprobaciones, pasan |
| Enemigo nuevo | unos 4 | 1 | 0 | 151, pasan |
| Ajuste en la pausa | unos 4 | 1 | 0 | 155, pasan |

Las dos últimas duraciones son aproximadas: un límite de uso las interrumpió al final. En la primera,
`context` puso otro sistema por delante para «waves of enemies» y «save best score».

`find` con palabras no vistas: 5 de 7, y 2 de 3 necesidades sin pieza reconocidas. **No alcanza el
90 %** de la entrega 1. Las consultas de la medición final formarán la siguiente reserva.

### Medición final (27 de diciembre)

| Tarea | Minutos antes | Minutos después | Tokens antes | Tokens después | API o rutas equivocadas | Comprobaciones |
| --- | --- | --- | --- | --- | --- | --- |
| Arena desde cero | 7,9 | 5,1 | 239 000 | 176 000 | 3 → 1 | 118 → 156 |
| Enemigo nuevo | unos 4 | 5,0 | 157 000 | 160 000 | 1 → 1 | 151 → 173 |
| Ajuste en la pausa | unos 4 | 3,6 | 169 000 | 163 000 | 2 → 3 | 155 → 150 |

- **Solo hay un ahorro claro al empezar un juego**, y se debe a la plantilla: el agente partió de ella.
- **En tareas pequeñas no se aprecia ahorro.** Una fue más lenta y la otra algo más rápida, dentro de lo que
  cambia de una pasada a otra. Los dos tiempos iniciales son aproximados.
- La pieza que antes escribían los agentes para el ajuste, ahora la encuentran hecha.
- Hay una pasada por tarea: orienta, no demuestra.

`find` con palabras no vistas en ninguna de las dos rondas: 13 de 16 (81 %) y 6 de 10 necesidades sin
pieza reconocidas. **El objetivo del 90 % sigue sin cumplirse.**

## 10. Entregas

Cada una es una rama revisable, con sus pruebas, y sirve aunque no llegue la siguiente.

| # | Entrega | Aceptación |
| --- | --- | --- |
| 0 | Medición inicial | Tres registros reales guardados fuera del repositorio |
| 1 | Base, `find`, `api`, `doctor`, regla de `AGENTS.md` | En el banco reservado: 90 % entre las 5 primeras y menos de 4 KB; el paquete exportado no contiene `agent/` |
| 2 | `check` y `test` | Un aviso, un error de script y una regla rota provocan fallo; las suites elegidas incluyen la que rompe un cambio conocido |
| 3 | `shot`, `sim`, `bench` | Imagen no vacía; una semilla que no se repite falla; sin pantalla, código 2 |
| 4 | `new` y `action_2d` | Con una orden: importación limpia, pruebas en verde, captura y partida simulada; exporta a Linux y Web |
| 5 | Godot 4.8 | Lo de la sección 8, con suites y ejemplo |
| 6 | Medición final | Mismas tareas; se publica el resultado aunque sea malo |
| 7 y 8 | Primera persona 3D; narrativa o turnos | Diseño breve propio antes de empezar |

En todas: se instala desde el ZIP en un proyecto ya existente, las 110 suites siguen pasando y ninguna declaración pública cambia o desaparece.

## 11. Riesgos y cómo se tratan

| Riesgo | Tratamiento |
| --- | --- |
| `__pycache__` dentro del addon haría que el gestor rechazara actualizar («Unmanaged addon file») | La entrada desactiva el bytecode antes de importar nada; una prueba usa el kit y después el gestor |
| El inventario deduce dependencias de cada `NucleusX` que lee, y los sinónimos romperían los perfiles 2D y 3D | `build_addon_manifest.py` trata `agent/` como común y sin dependencias de clases |
| Se ejecuta código del proyecto con permisos del usuario | Solo rutas dentro del proyecto, sin `shell=True`, sin red y siempre con tiempo límite |
| `test` no ve un efecto lejano | La salida dice «suites cercanas»; `--all` antes de unir |
| Windows, macOS y Linux difieren en rutas, consola y carpeta de usuario | Concentrado en `engine`; pruebas unitarias en CI con Windows y Linux. macOS queda sin probar |
| El kit y las guías se contradicen con el tiempo | Una prueba ejecuta las órdenes que citan `AGENTS.md` y las plantillas |

## 12. Cambio de la regla en `AGENTS.md`

Hoy: «Root docs/examples/labs/tests/tools are development-only.» Se mantiene y se añade:

> `addons/nucleus/agent` is the only development tooling shipped with the addon. It stays behind
> `.gdignore`, is never referenced by runtime or editor code, uses only the Python standard library
> and never reaches an exported game.

Una comprobación estática lo hace cumplir.

## 13. Decisiones menores tomadas

- Los nombres de comandos, el código y los mensajes van en inglés, como el resto de Nucleus.
- `nucleus_dev.py` sigue para mantener Nucleus y toma de `agent/kit` el lector de clases.
- El MCP queda como nota opcional en la guía, sin instalar ni recomendar uno concreto hasta probarlo.
- La versión pasa a `0.42.0-dev.1` en la entrega 1.

## 14. Cambios respecto a lo aprobado

| Previsto | Hecho | Motivo |
| --- | --- | --- |
| Carpeta `_shared` entre plantillas | `new` combina `game_kit` y la plantilla | Con una sola plantilla no hay nada que compartir. Se extraerá con la segunda |
| 700 líneas de GDScript | 795 en total, 560 sin blancos ni comentarios | Se añadieron ajustes y dos idiomas |
| Reglas sin escenas | La puntuación, sí. La arena se simula con su escena real y semilla | Usa cuerpos físicos de Nucleus; `sim` comprueba que la semilla se repite |
| Partida de unos dos minutos | Unos 30 segundos | Las oleadas son datos: `game/arena/waves.tres` |
| Ajuste de streaming de texturas | Solo guía | No se puede medir sin una tarjeta gráfica real |
| — | `NucleusUISettingStepper` | Dos agentes tuvieron que escribir la misma pieza en la medición inicial |
