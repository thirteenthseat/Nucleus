# Nucleus por capas: diseño

Fecha: 1 de enero de 2027. Estado: **aprobado y construido** (0.43.0-dev.1).

## 1. Para qué

Que adaptar Nucleus a un juego nuevo sea añadir código y Resources, sin modificar el addon, y que eso se compruebe solo.

Dos condiciones mandan sobre todo lo demás: **seguir siendo agnóstico** y **agilizar el desarrollo de verdad**. Una
fase que solo ordene carpetas no entra.

**No es objetivo:** kits, plantillas, Autoloads nuevos ni tocar los juegos.

**Sería un fracaso** obligar a los cuatro juegos a cambiar rutas sin ganar nada a cambio.

## 2. Cómo está hoy

Medido sobre `f28dca1` y las copias de Nucleus de los cuatro juegos.

| Regla | Situación |
| --- | --- |
| Adaptar sin tocar el núcleo | **Se cumple.** Ningún archivo de Nucleus modificado en los cuatro juegos |
| Dependencias hacia dentro | `core` no depende de nada de fuera. 3 enlaces de `components` a módulos opcionales |
| Módulos independientes | `performance` conoce `scatter` y `terrain`. `development_tools` conoce `performance` |
| `core` sin nodos | **No.** 26 nodos: servicios y conectores de ajustes, controles, audio, carga, guardado y escenas |
| Herencia de dos niveles | Se cumple dentro del addon: ninguna clase pasa de un padre propio |
| Contratos `@abstract` | 5 clases. Otras 17 que se heredan como contrato no lo declaran |
| Autoloads mínimos | Seis, conectados en los cuatro proyectos. Unos 20 componentes los llaman directamente |
| Sin géneros en la parte común | **No.** `combat`, `progression`, `encounters` y `turns` están en `components` |
| Dos casos de uso | De 87 áreas, 19 las usan dos juegos o más, 20 uno y 48 ninguno de forma directa |

Lo último no prueba que sobren: tres juegos siguen en la 0.41, un área puede usarse a través de otra y las últimas
piezas acaban de llegar. Sí dice dónde está el riesgo: hay mucho construido que ningún juego ha puesto a prueba.

## 3. Enfoques

- **A. Mover todo a `core`, `components`, `adapters` y `game`.** Las carpetas quedarían como en las reglas. Cambian las
  rutas de los seis Autoloads en los cuatro juegos; el plugin trata una ruta distinta como conflicto y necesitaría una
  migración. No ahorra ni una línea al hacer un juego.
- **B. Hacer cumplir las reglas sin mover lo que ya se usa.** Un control automático impide que vuelvan a romperse, se
  arreglan las excepciones y dos juegos mínimos prueban que se puede adaptar. **Recomendado.**
- **C. Aplicar las reglas solo a lo nuevo.** No cuesta nada, pero nadie vigila y no se sabe si funciona.

Con B, la carpeta `adapters` no se crea: el control lleva una lista de qué partes de `core` son lógica y cuáles
adaptadores. El límite es el mismo; cambia dónde vive el archivo. Lo nuevo de ese tipo irá donde diga la lista.

## 4. Fases

Cada una sirve por sí sola, se aprueba y se une aparte, y se puede parar después de cualquiera.

### Fase 1. Control de capas y contratos

*Qué agiliza:* los errores de arquitectura y las piezas a medio implementar se ven al momento, no jugando.

- `static_checks.py` comprueba: lógica sin `SceneTree` ni Autoloads; nada de `core` hacia fuera; nada de `components`
  hacia módulos; módulos sin conocerse; ninguna ruta hacia un juego; como mucho dos niveles de herencia.
- Las excepciones de hoy van en una lista con su motivo. Una excepción nueva falla; una que ya no hace falta, también.
- `@abstract` en las bases que no hacen nada por sí solas: efectos, requisitos, costes, filtros, puntuaciones,
  fuentes de movimiento, consideraciones de IA y similares. Nadie crea hoy la mayoría directamente;
  `NucleusPlanarMotionSource3D` sí se crea en dos sitios y se revisa aparte. `NucleusItemDefinition` y
  `NucleusUIOptionStepper` se usan tal cual y no cambian.

*Hecho cuando* un archivo de prueba que rompe cada regla hace fallar el control y los cuatro juegos no usan
directamente ninguna base que pase a ser abstracta.

### Fase 2. Dos juegos mínimos de prueba

*Qué agiliza:* enseña qué falta al empezar un juego antes de que lo descubras tú en uno de verdad.

- En `tests/consumers`, fuera del addon: uno en 2D de acción y otro de turnos sin personaje. Sin arte y de una pantalla.
- Solo pueden añadir código y Resources. Los dos tienen menú, opciones, guardado, teclado y mando, y pausa.
- Cada uno sustituye algo mediante un contrato: un efecto propio, un ajuste propio, otro formato de guardado.
- Se apunta todo lo que hubo que escribir que no fuera regla del juego. **Lo que se repita en los dos, y solo eso, es
  candidato a componente**, con su diseño aparte. La regla de los dos casos queda así cubierta con código real.

No son plantillas: no se instalan, no se copian y no se ofrecen al empezar un proyecto.

*Hecho cuando* pasan en las comprobaciones automáticas con el addon empaquetado, sin modificarlo.

### Fase 3. Separar lo que une módulos

*Qué agiliza:* se puede quitar un módulo sin romper otro. Poco tiempo ahorrado: es la fase más prescindible.

- `NucleusEncounterReward` pasa al módulo de botín y `NucleusBiomeProfile3D` al de terreno.
- El conector de rendimiento con terreno y dispersión pasa a `modules/integrations`, el único sitio que puede conocer
  varios módulos. Las órdenes de desarrollo que miden rendimiento, también.
- Conservan nombre de clase y UID. Ningún juego usa hoy ninguna de esas áreas salvo el botín, que no se mueve.

### Fase 4. Géneros fuera de la parte común

*Qué agiliza:* menos ruido al buscar. Solo compensa aprovechando que se actualiza Nucleus en los juegos.

- `combat`, `progression`, `encounters` y `turns` pasan a `modules`. Atributos, estados y reservas de valor se quedan:
  sirven igual para energía, combustible o reputación.
- Antes se listan las rutas que usa cada juego. Si una fase de actualización de los juegos no está en marcha, se espera.

## 5. Lo que propongo no hacer

- **Cambiar de sitio los seis Autoloads.** Coste seguro en cuatro juegos y ninguna ventaja al desarrollar.
- **Poner `setup()` a todos los componentes.** En Godot `@export` ya hace explícita la dependencia, y pedir a mano los
  seis servicios alargaría cada escena. Se añade solo donde una prueba o un juego necesite otro servicio.
- **Borrar las 48 áreas sin uso.** El catálogo las marcará como «sin probar en un juego» para que ni tú ni un agente
  las toméis por probadas. Qué se retira lo decides tú, con la fase 2 delante.

## 6. Riesgos

- Una base que pasa a `@abstract` rompe a quien la cree directamente. Se busca en los juegos antes, y queda en la guía de
  versión.
- Un control con demasiadas excepciones no sirve. Si en la fase 1 salen más de diez, se para y se consulta.
- Los juegos mínimos pueden crecer. Si uno pasa de unas 300 líneas, se recorta el juego, no se amplía Nucleus.

## 7. Cómo se sabrá que agiliza

Se anota en la fase 2 cuántas líneas de cada juego mínimo no son reglas suyas, y se repite la cuenta tras cada componente
que salga de ahí. Si no baja, ese componente no entra.

## 8. Qué salió

- **Control:** seis excepciones, todas de reglas sin estado que consultan los ajustes o los controles.
- **Juegos mínimos:** los dos repetían 62 líneas idénticas de menú, pausa y opciones. De ahí salen `NucleusUIPause` y
  `NucleusUIListScreen`; tres juegos reales tenían su propia pausa. Lo que rodea a las reglas baja de 101 a 66 líneas en
  el de acción y de 116 a 81 en el de turnos.
- **Dos fallos que no se veían:** para cambiar cómo se guarda había que editar el addon (ahora `nucleus/save/profile`), y
  un guardado en JSON con un número entero no se podía volver a leer.
- **Cambios sobre lo escrito:** la recompensa de encuentros y los biomas van a `modules/integrations`, no a botín y
  terreno, porque unen más de dos módulos. Los puntos de interés van con los biomas. La fase 4 no esperó a la
  actualización de los juegos, por decisión del usuario.
- **Actualizar un juego:** Emoji Arena, en una copia, pasa sus 137 suites cambiando dos rutas de una escena. Los otros tres
  no usan nada de lo que se movió.
