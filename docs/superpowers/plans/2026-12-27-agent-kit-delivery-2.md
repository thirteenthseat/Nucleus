# Kit de agente, entrega 2: `check` y `test`

**Objetivo:** que un agente sepa con una orden si su cambio carga, respeta las reglas y no rompe nada
cercano. **Diseño:** [agent-kit](../specs/2026-12-27-agent-kit-design.md). Las restricciones globales son
las de la [entrega 1](2026-12-27-agent-kit-delivery-1.md).

- [x] `check` importa, carga todo el juego y pasa su `architecture_test.gd`. Un aviso, un error de script y
  una regla rota lo hacen fallar.
- [x] `test` elige las suites que dependen del cambio, las más cercanas primero, y repite las que fallaron.
- [x] Lo que no sabe situar ejecuta todo.
- [x] Al agotar el tiempo termina también los procesos hijos.
- [x] Ambos se prueban con el motor real en `scripts/ci/check_game_kit.py`.

## Lo que se midió

En un juego con 129 suites, un cambio en un efecto de carta rompe tres. La primera versión, a dos pasos,
no eligió ninguna: la cadena pasa por el catálogo y un archivo de datos. Desde entonces los datos, las
escenas y los ayudantes de prueba cuentan como parte de quien los usa. El precio es elegir más suites,
y por eso van en dos tandas: si fallan las cercanas, las demás esperan.
