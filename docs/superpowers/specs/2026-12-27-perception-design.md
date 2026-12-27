# Percepción de enemigos: diseño

Fecha: 27 de diciembre de 2026. Estado: **pendiente de aprobación**.

## 1. Para qué

Que un enemigo note al jugador poco a poco, recuerde dónde lo vio, oiga ruidos y se rinda, sin que cada
juego lo programe desde cero. Nucleus ya sabe si algo está dentro del ángulo de visión, a distancia y sin
paredes en medio, pero es todo o nada: al taparse, lo olvida al instante. Tampoco oye.

**Conseguido cuando** un enemigo de sigilo se monta combinando piezas y eligiendo números, sin escribir código
para notar, recordar ni olvidar.

**No es objetivo:** moverse, atacar, animar, sonar, avisar a los compañeros, dibujar el cono de visión, calcular
la luz ni guardar partida con el estado de alerta.

**Sería un fracaso** repetir la visión que ya existe, crear un gestor global o imponer un tipo de enemigo.

## 2. Lo que ve quien lo usa

| Estado | Qué sabe | Qué suele hacer el juego |
| --- | --- | --- |
| `UNAWARE` | Nada | Patrulla |
| `SUSPICIOUS` | Algo ha visto u oído, y dónde | Se para, mira, se acerca |
| `ALERT` | Está seguro | Persigue |
| `SEARCHING` | Lo ha perdido, y recuerda dónde | Busca por allí |

- La certeza va de 0 a 1. Sube mientras te percibe y baja cuando no.
- Al llegar a 0,35 sospecha; a 1 está seguro.
- Si estaba seguro y la certeza vuelve a 0, busca. Pasado su tiempo sin notar nada, se rinde.
- Mientras busca, si vuelve a verte le basta con llegar a 0,35 para estar seguro: ya sabe que andas cerca.
- Un ruido mientras busca le hace ir hacia él y reinicia la búsqueda, pero no lo pone seguro por sí solo: una
  piedra lanzada lo distrae.
- Una sospecha que baja a 0 aún dura unos segundos, para que le dé tiempo a ir a mirar. Después se olvida.

Valores de partida, tomados de las criaturas de Long Descent: 0,7 s para estar seguro, 2,2 s para olvidar y
15 s de búsqueda. Los 4 s de sospecha y el 0,35 son propuesta mía. Todos se cambian.

## 3. Enfoques

| Enfoque | A favor | En contra |
| --- | --- | --- |
| **1. Ampliar lo que hay (elegido)** | No repite la visión; sirve en 2D y 3D; reglas comprobables sin ventana | Hay que combinar varias piezas |
| 2. Sistema independiente | Un solo componente | Dos visiones que mantener |
| 3. Solo las reglas | Lo más pequeño | Cada juego programa su vista y su oído |

El usuario eligió el 1 el 27 de diciembre.

## 4. Piezas

```text
NucleusTargetingAgent (ya existe: sensores, ángulo, distancia, paredes)
        │ a quién ve ahora
        ▼
NucleusPerception ◄── NucleusNoise ── NucleusNoiseEmitter
        │ usa NucleusAwareness (reglas) y NucleusPerceptionProfile (números)
        ▼
señales y consultas para el juego · NucleusAIPerceptionContextProvider para la IA
```

Todo en `addons/nucleus/components/gameplay/perception/`, salvo el proveedor, que va en `modules/ai/` porque
ese módulo es opcional.

### `NucleusAwareness` (RefCounted)
Las reglas de la sección 2, sin nodos ni tiempo propio.
- `step(delta, strength)`: `strength` de 0 (no percibe) a 1. Sube `strength * delta / notice_seconds`.
- `remember(position)`, `add(amount)`, `give_up()`, `reset()`.
- `level`, `state`, señal `state_changed(current, previous)`.
- Un paso largo da el mismo estado final que varios cortos; las pruebas lo comprueban.

### `NucleusPerceptionProfile` (Resource)
`notice_seconds`, `forget_seconds`, `suspicion_seconds`, `search_seconds`, `suspicion_at`, `strength_at_limit`, `sight_distance`,
`hearing` (multiplica el alcance de los ruidos; 0 es sordo), `wall_mask` y `through_walls`. Es compartido: nunca se
modifica en marcha.

### `NucleusPerception` (Node)
- Recibe `targeting_agent` (sin él es ciego) y `profile`.
- En cada paso de física: si el agente tiene objetivo, lo percibe y recuerda su posición; si no, baja.
- La fuerza de la vista va de 1 al lado a `strength_at_limit` a `sight_distance`, multiplicada por la visibilidad
  del objetivo. Con `sight_distance` 0 no cuenta la distancia. Fuerza 0 es no verlo.
- Señales `state_changed` y `noise_heard`. Consultas: estado, certeza, si lo ve ahora, objetivo y última posición
  (`get_last_known_position_2d()` y `_3d()`, como hace `NucleusTargetable`).
- `alert_to(position)`: para que el juego avise a un compañero o lo despierte.
- Al salir del árbol se reinicia. En una reserva de objetos, el juego llama a `reset()` al reutilizarlo.

### `NucleusTargetable.visibility` (nueva, 1 por defecto)
De 0 a 1. El juego la baja al agacharse o en la oscuridad. Con 1 nada cambia para quien ya usa la pieza.

### `NucleusNoiseEmitter` (Node) y `NucleusNoise` (RefCounted)
- `make_noise(radius, tags)` desde su nodo 2D o 3D: pasos, un disparo, algo que cae.
- El ruido llega a quien esté a menos de `radius * hearing`. Suma a la certeza de 0, en el límite, a 1, al lado, y como
  mínimo la deja en sospecha. Un ruido suelto y lejano hace mirar; varios pasos seguidos delatan.
- Con `wall_mask`, un muro en medio multiplica el alcance por `through_walls`. Sin ella los muros no cuentan. Los
  cuerpos del que oye y del que hace el ruido no son muros.
- Nadie oye sus propios ruidos. `ignored_noise_tags` evita que se asusten entre compañeros.
- Si ya lo está viendo, un ruido no le cambia la posición recordada.
- Los oyentes se encuentran con un grupo de escena de Godot, no con un gestor. Solo se oye dentro del mismo mundo
  2D o 3D.

### `NucleusAIPerceptionContextProvider`
Da a la IA por utilidad el estado, la certeza, si lo ve y la última posición, como el proveedor de objetivos actual.

## 5. Decisiones menores tomadas

- **La alerta es del enemigo, no de cada jugador.** Con dos jugadores, un guardia alertado por uno nota al otro al
  momento. Medidores por jugador complican todo y ningún juego lo pide aún.
- **La búsqueda cuenta desde que lo pierde**, no desde que llega al sitio: la pieza no sabe de movimiento. El juego
  puede acortarla con `give_up()`.
- **La vista usa un solo punto del objetivo**, el que ya usa la selección. Quien asoma solo un brazo no se ve.
- Los rayos los sigue lanzando y repartiendo el agente; la percepción solo hace cuentas.

## 6. Pruebas, todas sin ventana

1. **Reglas:** cada cambio de estado, pasos largos y cortos, olvidar, rendirse y reiniciar.
2. **Guardia 2D con física real:** te nota de frente, no por la espalda ni tras un muro, tarda más de lejos o
   agachado, y al taparte te busca donde te vio. Una piedra lo distrae sin alertarlo.
3. **Criatura 3D ciega:** solo oye. Un paso la hace sospechar, varios la alertan, el muro amortigua, y no se oye a sí
   misma.
4. **Vida de los nodos:** el objetivo se borra mientras lo persigue, el enemigo sale y vuelve al árbol, dos enemigos
   comparten perfil sin mezclarse.
5. La suite completa, porque se toca `NucleusTargetable`.

Los casos 2 y 3 son los dos usos independientes que exige `AGENTS.md`. **No demuestran** que un enemigo dé miedo o sea
justo: eso se ve jugando.

## 7. Entrega

Una rama con reglas, vista, oído, IA y guía corta con un ejemplo de montaje. Long Descent no se toca. Versión: sigue la
0.42.0-dev.1, porque todo es añadido y aún no se ha publicado.
