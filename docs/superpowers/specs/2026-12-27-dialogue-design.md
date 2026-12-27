# Diálogos: diseño

Fecha: 27 de diciembre de 2026. Estado: **pendiente de aprobación**.

## 1. Para qué

Escribir conversaciones como un guion y que Nucleus las lleve: quién habla, qué va después, qué se puede responder y
qué se recuerda. Hoy Nucleus escribe una frase letra a letra, pero no sabe cuál viene después. The Night Samaritan
tuvo que hacerse su propia pieza de frases.

**Conseguido cuando** una conversación con respuestas y memoria funciona escribiendo un archivo y colocando dos nodos.

**No es objetivo:** retratos, bocadillos, cámara, voces, misiones, relaciones entre personajes, varias conversaciones a
la vez en un mismo reproductor, un editor visual ni guardar a mitad de una frase.

**Sería un fracaso** que el formato acabara siendo un lenguaje de programación, imponer un aspecto o que un error de
escritura se descubriera jugando.

## 2. El guion

Archivos de texto UTF-8 con extensión `.talk`. No se usa `.dialogue` porque ya es la de otro addon conocido.

```text
// Primera noche
== saludo
El ascensor se detiene con un golpe seco.
Matilde: Buenas noches. ¿Sube? #MATILDE_SUBE
Matilde: Ya nos conocemos, {jugador}. [si conoce_a_matilde]
? Sí, al quinto. -> subir
? ¿Quién es usted? [si no conoce_a_matilde] -> quien
? (No decir nada)
Matilde: Qué poco hablador.

== quien
Matilde: Llevo aquí más que el ascensor.
! conoce_a_matilde
-> saludo

== subir
@ puerta cerrar
-> fin
```

| Se escribe | Significa |
| --- | --- |
| `== nombre` | Empieza una parte |
| `Nombre: frase` | Alguien habla. Sin nombre, narra |
| `? respuesta -> parte` | Respuesta a elegir. Sin flecha, sigue debajo de las respuestas |
| `[si algo]`, `[si no algo]`, `[si algo y no otra]` | Solo aparece si se cumple. Al final de frases y respuestas |
| `! algo`, `! no algo` | Lo recuerda, o lo olvida |
| `@ aviso datos` | Avisa al juego para que haga algo |
| `-> parte`, `-> fin` | Salta o termina |
| `#CLAVE` | Clave de traducción, al final de la frase, en mayúsculas |
| `{dato}` | Lo rellena el juego |
| `//` | Comentario, al empezar la línea |

- También valen `if`, `not`, `and` y `end`. Una parte no puede llamarse `fin` ni `end`.
- El nombre es lo que va antes del primer `: `. Para narrar con dos puntos, o empezar por un símbolo, se pone `\` delante.
- `[b]` y demás formato de texto se conservan: solo es condición lo que empieza por `[si ` o `[if ` y cierra la línea.
- Las respuestas seguidas forman un grupo. Si ninguna se cumple, sigue debajo.
- Una parte que se acaba sin salto termina la conversación. Nunca entra sola en la siguiente.

**Errores**, con archivo y línea: salto a una parte que no existe, parte repetida o vacía, texto antes de la primera
parte, condición mal escrita. Salen todos de una vez al abrir el archivo, y la conversación no empieza con errores.
Un bucle sin frases se corta con un aviso en vez de colgar el juego.

## 3. Enfoques

| Enfoque | A favor | En contra |
| --- | --- | --- |
| **1. Guion de texto (elegido)** | Se escribe y corrige rápido; se lee de un vistazo | Hay que hacer y mantener el lector |
| 2. Fichas en el inspector | No hay formato que aprender | Decenas de fichas anidadas por conversación |
| 3. Addon externo | Ya está hecho | Otra dependencia; compatibilidad con 4.8 sin comprobar |

El usuario eligió el 1 el 27 de diciembre.

## 4. Piezas

En `addons/nucleus/modules/dialogue/`, como módulo opcional y sin Autoload.

```text
archivo .talk ─► NucleusDialogue ─► NucleusDialoguePlayer ─► señales para el juego
                                        │        ▲                 │
                              NucleusDialogueMemory       NucleusDialogueView (opcional)
```

- **`NucleusDialogue` (Resource):** el guion ya leído y su lista de errores. Se asigna en el inspector o con `load()`.
  `parse(text)` permite crearlo desde código.
- **`NucleusDialogueFormatLoader`:** hace que Godot abra los `.talk`. Comprobado el 27 de diciembre con una prueba
  desechable en 4.8: se carga y se incluye al exportar sin configurar filtros.
- **`NucleusDialoguePlayer` (Node):** lleva la conversación. No dibuja ni lee teclas.
  - `start(dialogue, section = &"")`, `advance()`, `choose(index)`, `stop()`, `is_active()`.
  - Señales `line_started(line)`, `choices_offered(choices)`, `event_reached(name, arguments)`,
    `finished(completed)`; `completed` es falso si se cortó.
  - `values`: los datos para `{dato}`. Uno que falte se deja a la vista, para que se note.
- **`NucleusDialogueMemory` (Resource):** lo que se recuerda, en sí o no. Varios personajes pueden compartirla. El juego
  también puede escribir en ella, por ejemplo `tiene_llave`. Avisa de los cambios y ofrece `capture_state()` y
  `restore_state()` para el guardado de Nucleus.
- **`NucleusDialogueSpeaker` (Resource):** nombre visible, color y velocidad de un personaje. Es opcional.
- **`NucleusDialogueView` (Node):** une el reproductor con un texto, un nombre y un contenedor de respuestas que pone el
  juego. Usa `NucleusUITypewriter`.
  - Avanzar completa primero la frase; la segunda vez pasa a la siguiente.
  - Las respuestas son botones, o la escena que se le dé. La primera recibe el foco: sirve con ratón, teclado, mando y
    táctil.
  - `auto_advance_seconds` pasa solo las frases; 0 espera al jugador.
  - `word_started(letters)` avisa de cada palabra, para poner voz por sílabas como en The Night Samaritan.

## 5. Traducciones

Se usa el sistema de Godot. Con `#CLAVE` se busca la clave, y si no está traducida se muestra la frase escrita. Sin clave
se busca por la propia frase. Los `.talk` se añaden a la recogida de textos que Nucleus ya hace en el editor. Los nombres
también se traducen. Si se cambia de idioma con una frase en pantalla, se vuelve a mostrar traducida y completa.

## 6. Decisiones menores tomadas

- **La memoria es solo sí o no.** Sin números ni cuentas: «tiene 10 monedas» lo decide el juego y lo escribe como
  `puede_pagar`.
- **Las respuestas que no se cumplen se ocultan**, no salen en gris.
- **Se guarda la memoria, no la frase actual.** Al cargar, la conversación empieza de nuevo.
- **No pausa el juego.** Quien quiera pausar lo hace al empezar y al recibir `finished`.
- **Se escribe en un editor de texto cualquiera.** No habrá colores ni ayuda dentro de Godot en esta entrega.

## 7. Pruebas, todas sin ventana

1. **Lector:** cada fila de la tabla, los caracteres `\`, tildes, finales de línea de Windows, y cada error con su línea.
2. **Visitante de ascensor:** frases que pasan solas, un ritmo por personaje, aviso por palabra y dos idiomas.
3. **Aventura con respuestas:** condiciones, memoria compartida entre dos personajes, avisos al juego, y guardar y cargar.
4. **Casos feos:** parar o empezar otra conversación desde una señal, borrar la escena a medias, elegir una respuesta que
   no existe, un bucle sin frases y un guion con errores.
5. **Exportación:** un `.talk` se abre desde un paquete exportado.
6. La suite completa y las revisiones del proyecto.

Los casos 2 y 3 son los dos usos independientes que exige `AGENTS.md`. **No demuestran** que sea cómodo escribir
conversaciones largas: eso lo dirá la primera de verdad.

## 8. Entrega

Una rama con lector, reproductor, memoria, vista, traducciones y guía corta con ejemplo. The Night Samaritan no se toca.
Sigue la versión 0.42.0-dev.1: todo es añadido.
