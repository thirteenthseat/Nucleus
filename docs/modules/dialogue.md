# Dialogue: conversations written as a script

`addons/nucleus/modules/dialogue` reads `.talk` text files and carries the conversation: who
speaks, what comes next, what can be answered and what is remembered. It is optional, has no
Autoload, and leaves the story, the look and the voices to the game.

## The script

```text
// First night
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

| Written | Means |
| --- | --- |
| `== name` | A part begins |
| `Name: line` | Somebody speaks. Without a name, the narrator |
| `? answer -> part` | An answer. Without an arrow it goes on below the answers |
| `[si a]`, `[si no a]`, `[si a y no b]` | Only if it holds. At the end of any line |
| `! fact`, `! no fact` | Remembers it, or forgets it |
| `@ notice data` | Tells the game, without waiting for it |
| `-> part`, `-> fin` | Goes there, or ends |
| `#KEY` | Translation key, at the end, in capitals |
| `{data}` | Filled in by the game |
| `// comment` | At the start of a line |

- `if`, `not`, `and` and `end` work too.
- Names of parts, facts and notices are one word, such as `conoce_a_matilde`.
- `\` at the start narrates the line as it is: `\Dice: nada.`
- BBCode such as `[b]` is kept in the lines. Answers are plain text.
- Answers that do not hold are hidden. If none holds, it goes on below.
- A part that runs out ends the conversation. It never falls into the next one.

Any text editor will do. Mistakes are logged with file and line when the script is opened, all at once,
and `errors` keeps them. A script with errors does not start.

## In the scene

```text
Conversation
├── NucleusDialoguePlayer
├── NucleusDialogueView        assign `player` and the controls below
└── PanelContainer             `panel`
    └── VBoxContainer
        ├── Label              `name_label`
        ├── RichTextLabel      `text_label`
        └── VBoxContainer      `choices_container`
```

```gdscript
const GREETING: NucleusDialogue = preload("res://story/matilde.talk")


func _on_matilde_used() -> void:
	player.values = {"jugador": player_name}
	if player.start(GREETING) == OK:
		character.set_physics_process(false)


func _on_dialogue_finished(_completed: bool) -> void:
	character.set_physics_process(true)


func _on_event_reached(event: StringName, arguments: String) -> void:
	if event == &"puerta":
		door.play(arguments)
```

The view completes the line on the first press and goes on with the second. It works with `ui_accept`,
a click or a touch on the panel, and gives the focus to the first answer. Set `auto_advance_seconds`
for lines that pass by themselves. Without a view, connect `line_started` and `choices_offered`, and call
`advance()` and `choose(index)`.

`NucleusDialogueSpeaker` gives a character its name on screen, colour and speed. `word_started(letters)`
tells of each word while it is written, for voices made of syllables.

## Memory

Facts are yes or no. Assign the same `NucleusDialogueMemory` to several players to share it. The game
writes in it too: `memory.set_fact(&"puede_pagar", coins >= 10)`.

```gdscript
save_session.register_participant(&"dialogue", memory.capture_state, memory.restore_state)
```

A memory saved as a `.tres` stays loaded between games: call `clear()` for a new one. The line on
screen is not saved: after loading, the conversation starts again.

## Translations

Godot's own. With `#KEY` it looks up the key and falls back to the written line; without it, it looks up
the line itself. Names are translated too. With the Nucleus plugin enabled, `.talk` files add their
texts to Godot's translation template. On a change of language the line on screen changes too.

## Good to know

- `finished` always comes, also when the player leaves the tree or another conversation starts.
- A loop that waits for nobody is cut with an error.
- The view follows the pause of the game. To talk while paused, set `process_mode` of the view.
- With reduced motion the lines appear complete, and `word_started` is silent.

Rules: `tests/headless/dialogue_test.gd`. Real frames and input: `tests/smoke/dialogue_smoke.tscn`.
