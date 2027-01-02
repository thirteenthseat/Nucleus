# Nucleus: what already exists

Generated from the registry of the Nucleus repository. For agents working in a game that has this addon.

Before you write a system, find it here.

1. If Godot does it alone, use Godot.
2. If it is here, open the script, read its `##` comments and compose with it. Its folder is under
   `addons/nucleus/`; find any other class with `grep -rl "class_name NucleusX" addons/nucleus`.
3. If it does not fit, write your own in the game and say why in one line. Do not force it.
4. In a game, never edit `addons/nucleus/`. Never give one value two owners: do not write a property that
   a Nucleus node already writes. (In the Nucleus repository, its root `AGENTS.md` rules instead.)
5. `*` means that no real game has used it yet: it is tested, but try it early.
6. If a file is missing, this project removed it with the 2D or 3D profile.

`NucleusApp`, `NucleusSettings`, `NucleusInput`, `NucleusAudio`, `NucleusSave` and `NucleusSceneFlow` are
Autoloads, ready while the plugin is enabled. Everything else is a Node or a Resource that you add where it is needed.

A path that is not in this project belongs to a part that was not installed, such as 3D in the 2D profile.

The addon does not add input actions or audio buses to the project. Pieces that read `move_left`, `move_right`,
`move_forward`, `move_back`, `look_*`, `interact` or `pause` need them in the InputMap, and sounds need the `Music`,
`SFX`, `Voice`, `UI` and `Ambient` buses.

**Not in Nucleus**, so write it in the game: quests and objectives (misiones), checkpoints (puntos de control), weapons, ammunition and reloading (armas), shops and crafting (tiendas, fabricación), a finished first-person or vehicle controller.

## Core

Examples: [agents/core.md](agents/core.md)

| Need | Use | Folder | The game brings |
| --- | --- | --- | --- |
| Start a game, handle app pause/quit · Arrancar el juego, pausa y cierre de la aplicación | `NucleusApp` | `core/application` | Game boot scene and state transitions |
| Player changes resolution or fullscreen · Resolución, pantalla completa y opciones gráficas | `NucleusSettings`, `NucleusSettingIds` | `core/settings` | Graphics presets and art-quality tradeoffs |
| Rebind keyboard, mouse, gamepad controls · Cambiar los controles de teclado, ratón y mando | `NucleusInputRebindCapture`, `NucleusInputRebindButtonBinding`, `NucleusResetInputBindingsBinding` | `core/input/rebinding` | Names and meaning of game actions |
| Local co-op with multiple gamepads · Cooperativo local con varios mandos | `NucleusLocalInputSession`, `NucleusLocalSeat`, `NucleusLocalPlayerInput` | `core/input/local` | Players, splitscreen and game modes |
| Play an impact sound or music · Reproducir sonidos y música | `NucleusAudio`, `NucleusAudioCue`, `NucleusMusicService`, `NucleusAudioOneShotPool` | `core/audio` | Sound assets, mixing and when to play |
| Switch menus, levels or restart · Cambiar de escena, nivel o menú, o reiniciar | `NucleusSceneFlow`, `NucleusSceneTransitionProfile` | `core/scene_flow` | Target scenes and player progress |
| Save and resume an adventure · Guardar y cargar la partida | `NucleusSave`, `NucleusSaveSession`, `NucleusSaveProfile`, `NucleusAutosavePolicy` | `core/save` | Serializable schema and migrations |
| Keep persistent object IDs stable · Identificadores estables para objetos que se guardan * | `NucleusWorldEntity`, `NucleusWorldRegion` | `modules/world_state` | What must survive between sessions |
| Show a loading overlay or preload scenes · Pantalla de carga y precarga de recursos | `NucleusResourceLoadQueue`, `NucleusLoadPlan`, `NucleusLoadEntry`, `NucleusWarmupSequence` | `core/loading` | Assets to load and UX thresholds |
| Translate UI and gameplay text · Traducir la interfaz y los textos | `NucleusLocalization`, `NucleusLocalizedMessage`, `NucleusLocalizedTextBinding`, `NucleusLocaleOptionBinding` | `core/localization` | Translation content and typography |
| Respect reduced motion and accessibility options · Movimiento reducido y accesibilidad | `NucleusMotionPolicy`, `NucleusUIAccessibilityPolicy`, `NucleusUIAccessibilityMetadata` | `core/accessibility` | Accessibility presentation and gameplay assistance |
| Diagnose errors and log important operations · Registrar errores y operaciones importantes | `NucleusLog`, `NucleusFileLogger` | `core/diagnostics` | Relevant failure messages and privacy |
| Format large numbers or bound integer arithmetic · Formatear números grandes y aritmética con límites * | `NucleusNumberFormatter`, `NucleusBoundedIntMath` | `core/utils/format` | Displayed units, numeric limits and economy policy |
| Add the game's own preferences to the settings · Menú de opciones y preferencias propias | `NucleusSettingsCatalog`, `NucleusBoolSettingDefinition`, `NucleusFloatSettingDefinition`, `NucleusUISettingRow`, `NucleusUISettingStepper`, `NucleusRangeSettingBinding` | `core/settings/catalog` | Which preferences exist, their defaults and their screen |
| Press-to-join lobby and pause when a gamepad disconnects · Sala para unirse pulsando y aviso de mando desconectado | `NucleusLocalLobby`, `NucleusLocalSeatGuard` | `core/input/local` | Characters, teams, rules and the message shown |
| Import gettext translations and extract source templates from scenes and message Resources · Extraer textos e importar traducciones gettext * | `NucleusTranslationTemplates`, `NucleusLocalizationProjectTools` | `modules/localization` | Translation content, source scope, fonts, language review and runtime arguments |
| Vibration, cursor and gamepad detection · Vibración, cursor y detección de mandos | `NucleusHaptics`, `NucleusCursor`, `NucleusGamepad` | `core/input` | When it vibrates and cursor art |
| Shuffle without repeats, ids, files and other small helpers · Barajar sin repetir, identificadores, archivos y otras utilidades | `NucleusShuffleBag`, `NucleusUuid`, `NucleusArrayUtils`, `NucleusNodeUtils`, `NucleusFileUtils` | `core/utils/collections` | What to draw and when |
| Window, platform and handheld detection · Ventana, plataforma y consolas portátiles * | `NucleusWindow`, `NucleusPlatform`, `NucleusHandheldDetector` | `core/window` | What changes on each platform |

## Gameplay

Examples: [agents/gameplay.md](agents/gameplay.md)

| Need | Use | Folder | The game brings |
| --- | --- | --- | --- |
| Health, stamina, shield or mana · Vida, resistencia, escudo o maná | `NucleusValuePool`, `NucleusRegenerator` | `components/gameplay/resources` | Resource rules and balancing |
| Hits, damage, invulnerability · Golpes, daño e invulnerabilidad | `NucleusHitbox2D`, `NucleusHurtbox2D`, `NucleusHitbox3D`, `NucleusHurtbox3D`, `NucleusDamageReceiver` | `modules/combat` | Hitbox shape, damage formulas and teams |
| Attack, dodge, cast or use an ability · Atacar, esquivar o usar una habilidad | `NucleusGameplayAction`, `NucleusActionChannel`, `NucleusActionSet` | `components/gameplay/actions` | Timing, damage and animation choreography |
| Buffs, debuffs, poison and temporary modifiers · Mejoras, penalizaciones, veneno y atributos | `NucleusStatusEffectContainer`, `NucleusStatusEffectDefinition`, `NucleusAttributeSet`, `NucleusAttributeModifier` | `components/gameplay/status` | Status effects and combat balance |
| Finite player or enemy states · Máquina de estados de jugador o enemigo * | `NucleusStateMachine`, `NucleusState` | `components/gameplay/state` | Concrete state rules and animations |
| Third-person character movement · Mover un personaje en 3D, tercera persona | `NucleusCharacterMotor3D`, `NucleusPlanarMotionSource3D`, `NucleusThirdPersonCameraRig3D`, `NucleusMovementFacing3D` | `components/gameplay/movement` | Locomotion feel, speeds and traversal specifics |
| 2D platformer or top-down controls · Mover un personaje en 2D: plataformas o vista cenital | `NucleusPlatformerMotor2D`, `NucleusTopDownMotor2D`, `NucleusMotionInput` | `components/gameplay/movement` | Platforming rules and camera feel |
| Interaction prompt and usable objects · Interactuar con objetos, puertas o personajes | `NucleusInteractable`, `NucleusInteractor`, `NucleusInteractionArea2D`, `NucleusInteractionArea3D`, `NucleusInteractionInput` | `components/gameplay/interaction` | Interaction ranges, costs and effects |
| Enemies detecting and selecting targets · Elegir un objetivo, fijarlo o detectarlo * | `NucleusTargetingAgent`, `NucleusTargetable`, `NucleusTargetAreaSensor2D`, `NucleusTargetAreaSensor3D` | `components/gameplay/targeting` | Aggro rules and combat behavior |
| Conversations with answers, conditions and memory · Conversaciones con respuestas, condiciones y memoria * | `NucleusDialoguePlayer`, `NucleusDialogueView`, `NucleusDialogueMemory` | `modules/dialogue` | Story, look, voices, portraits and what each notice does |
| Stealth: enemies that notice, hear, search and give up · Enemigos que te notan, oyen, buscan y se rinden * | `NucleusPerception`, `NucleusNoiseEmitter`, `NucleusPerceptionProfile` | `components/gameplay/perception` | Movement, attacks, warnings between enemies and what each noise is worth |
| Repeated projectiles, enemies or pickups · Crear y reutilizar proyectiles, enemigos u objetos * | `NucleusObjectPool`, `NucleusSpawner2D`, `NucleusSpawner3D`, `NucleusPooledLifetimeBinding` | `components/gameplay/pooling` | Spawn composition and capacity |
| Respawn or vehicle exit without clipping · Reaparecer o salir de un vehículo sin quedarse dentro de una pared * | `NucleusPlacementQueries2D`, `NucleusPlacementQueries3D` | `components/gameplay/movement` | Ordered candidate transforms and failure handling |
| Undo a game action after validation · Deshacer y rehacer una acción del juego * | `NucleusValidatedActionHistory` | `components/gameplay/state` | State schema, atomic restore and side effects |
| Retarget a camera and add shake · Cámara que sigue y tiembla | `NucleusCameraFollow2D`, `NucleusCameraFeedback2D`, `NucleusCameraFeedback3D`, `NucleusCameraImpulseProfile2D`, `NucleusCameraImpulseProfile3D` | `components/gameplay/camera` | Intensity, accessibility and art direction |
| AnimationTree character state integration · Unir animaciones al estado del personaje * | `NucleusAnimationTreeStateBinding`, `NucleusCharacterAnimationSetup3D`, `NucleusAnimationOneShotController` | `components/gameplay/animation` | Animation assets and transition semantics |
| Play the clips of another humanoid skeleton · Usar en un personaje los clips de otro esqueleto * | `NucleusAnimationLibrarySetup3D`, `NucleusAnimationRetargeter3D`, `NucleusHumanoidBoneMap3D` | `components/gameplay/animation` | Models, clips, licences and which clip plays |
| Feet on slopes, stairs and lifts without sliding · Pies apoyados en cuestas, escaleras y plataformas, sin patinar * | `NucleusFootPlacement3D` | `components/gameplay/animation` | Collision of the stairs, speed and what a step sounds like |
| Hand on a weapon, a handle or a ledge · Mano en un arma, un mando o un borde * | `NucleusHandReach3D` | `components/gameplay/animation` | What is equipped or touched, when, and the clips of the fingers |
| Many animated 3D characters without slowing down · Muchos personajes 3D animados sin perder rendimiento * | `NucleusAnimationAutoQuality3D`, `NucleusAnimationQualityController3D`, `NucleusAnimationQualityProfile3D` | `components/gameplay/animation` | Distances, who is always full and which modifiers are optional |
| Head that follows someone or something · Cabeza que mira a alguien o algo * | `NucleusHeadLook3D` | `components/gameplay/animation` | What deserves a look, turning the body and the eyes |
| Hair, tails and cloth that swing · Pelo, colas y ropa con inercia * | `NucleusSpringBones3D` | `components/gameplay/animation` | A model with those bones, and how stiff each thing is |
| 3D clips that change without jumps · Cambiar de animación 3D sin tirones * | `NucleusPoseSmoother3D` | `components/gameplay/animation` | Clips, states and their blends |
| Wrists and forearms that twist well · Muñecas y antebrazos que giran bien * | `NucleusForearmTwist3D` | `components/gameplay/animation` | Model, weights and clips |
| Ragdoll on death or impact · Muñeco de trapo al morir o recibir un impacto * | `NucleusRagdollSetup3D`, `NucleusRagdollController3D` | `components/gameplay/animation` | Rig, reactions and cinematic choices |
| Compose a grounded or floating 2D character · Componer un personaje 2D en suelo o flotando | `NucleusCharacterMotor2D`, `NucleusMotionSource2D`, `NucleusMovementFacing2D` | `components/gameplay/movement` | Jump rules, sprites, combat and level design |
| Animate four/eight-direction 2D sprites with temporary actions · Animar sprites 2D en cuatro u ocho direcciones * | `NucleusDirectionalSpriteAnimator2D`, `NucleusDirectionalSpriteProfile2D` | `components/gameplay/animation` | Art, motion and aim sources, action semantics and terminal states |
| Emit sustained circular, shotgun, line, lotus and spiral bullet patterns · Patrones de balas en 2D | `NucleusBulletField2D`, `NucleusBulletEmitter2D`, `NucleusBulletPattern2D` | `components/gameplay/pooling` | Damage, teams, collision policy, cadence and target-device budgets |
| First-person look, mouse capture and head bob · Mirar en primera persona, ratón capturado y balanceo | `NucleusLookRig3D`, `NucleusMouseCapture`, `NucleusCameraFov3D`, `NucleusCameraBob3D` | `components/gameplay/camera` | Player scene, speeds, hands and crouching |
| Cooldowns and scheduled updates · Enfriamientos y tareas periódicas | `NucleusCooldown`, `NucleusScheduledUpdate` | `components/gameplay/timing` | Which actions wait and how long |
| Temporary objects and things active only near the player · Objetos con tiempo de vida o activos solo cerca * | `NucleusLifetime`, `NucleusActivityGate` | `components/gameplay/lifecycle` | Durations and distances |
| Enemy waves and encounters · Oleadas de enemigos y encuentros * | `NucleusEncounterDirector`, `NucleusEncounterDefinition`, `NucleusEncounterWave` | `modules/encounters` | Enemies, difficulty and rewards |
| Experience, levels and unlockable abilities · Experiencia, niveles y habilidades desbloqueables | `NucleusProgressionTrack`, `NucleusUnlockGraph`, `NucleusAbilityLoadout` | `modules/progression` | Curves, costs and content |
| Turn-based play · Juego por turnos * | `NucleusTurnSession`, `NucleusTurnParticipant`, `NucleusTurnCounter` | `modules/turns` | Turn order, actions and win rules |

## UI

Examples: [agents/ui.md](agents/ui.md)

| Need | Use | Folder | The game brings |
| --- | --- | --- | --- |
| Build image-driven point-and-click screens with resolution-independent hotspots · Aventura de apuntar y pulsar con imágenes * | `NucleusAdventureSession`, `NucleusImageScreen`, `NucleusScreenHotspot` | `components/ui/interaction` | Artwork, room graph, puzzle rules, accessible focus UI and save flags |
| Menus and keyboard/gamepad focus · Foco de menús con teclado y mando | `NucleusUIFocusScope`, `NucleusUIFeedbackProfile` | `components/ui/focus` | Menu hierarchy and visual theme |
| Responsive HUD and safe area · Interfaz que se adapta a la pantalla y zona segura * | `NucleusUISafeArea`, `NucleusUIBreakpoints`, `NucleusUIResponsiveVisibility` | `components/ui/layout` | Breakpoints, art and hierarchy |
| Inventory slots, health bars and data-bound widgets · Barra de vida y controles unidos a datos | `NucleusUIValuePoolProgressBinding`, `NucleusUIAnimatedValue` | `components/ui/data` | Inventory or combat semantics |
| World-space NPC nameplates and health bars · Nombres y barras de vida sobre personajes 3D * | `NucleusUIWorldAnchor3D` | `components/ui/presentation` | Label design, visibility authorization |
| Toasts, prompts and tooltips · Avisos, notificaciones y ayudas emergentes | `NucleusUIToastHost`, `NucleusUIToastRequest`, `NucleusUITooltipBinding`, `NucleusUIFocusTip` | `components/ui/toast` | Wording, timing and priority |
| Screen flashes, fades and reduced-motion variants · Destellos, fundidos y efectos de pantalla | `NucleusUIScreenEffects`, `NucleusScreenShaderStack` | `components/ui/effects` | Effects art and intensity |
| Large scrolling equipment or item lists · Listas muy largas sin ir lento * | `NucleusUIVirtualList` | `components/ui/virtualization` | List content and item selection rules |
| Touch screen controls · Controles táctiles en pantalla * | `NucleusVirtualStick`, `NucleusTouchActionButton`, `NucleusTouchLookArea` | `components/ui/touch` | Touch layout, gestures and ergonomics |
| Select thousands of objects in a 2D editor · Buscar entre miles de rectángulos 2D * | `NucleusSpatialRectIndex2D` | `core/utils/geometry` | Object IDs, draw order and precision selection |
| Show active input glyphs and prompts · Iconos del botón del dispositivo activo | `NucleusUIInputGlyph`, `NucleusInputGlyphProfile` | `components/ui/input` | Localized action labels and glyph art |
| Show floating damage, healing or collection numbers in a 2D world · Números flotantes de daño o premio en 2D | `NucleusFloatingTextPresenter2D`, `NucleusFloatingTextProfile2D` | `components/gameplay/feedback` | Confirmed events, text, numeric precision and styles |
| Menus with several screens, back and remembered focus · Menús con varias pantallas, volver y ventanas | `NucleusUIScreenStack`, `NucleusUIScreen`, `NucleusUIModalHost`, `NucleusUIDialog` | `components/ui/navigation` | Layout, art, text and navigation order |
| Show the right keys for each device and player · Mostrar las teclas correctas a cada jugador | `NucleusUIInputPromptLine`, `NucleusInputLabels` | `components/ui/input` | Glyph art, wording and actions |
| Pixel art that fills the window with whole scales · Pixel art a escala entera | `NucleusPixelPerfectScaler` | `components/ui/display` | Base size, art and what the extra border shows |
| Reveal text letter by letter · Texto letra a letra * | `NucleusUITypewriter` | `components/ui/text` | Text, voices and when to continue |
| Animate controls: appear, slide, pulse · Animar controles de la interfaz | `NucleusUIMotion`, `NucleusUIMotionProfile`, `NucleusUITransitionProfile` | `components/ui/motion` | Which controls move and the art direction |
| Hold a button to confirm · Mantener pulsado para confirmar * | `NucleusUIHoldToConfirm` | `components/ui/interaction` | What is confirmed and its art |
| Ability buttons that show cost and cooldown · Botones de habilidad con coste y enfriamiento * | `NucleusActionButtonBinding` | `components/ui/gameplay` | Button art, order and which abilities |
| Mouse and gamepad together in one menu · Ratón y mando a la vez en los menús * | `NucleusPointerVisibility`, `NucleusUIHoverFocus`, `NucleusGamepadPause` | `components/ui/input` | The notice shown when the pad is lost |
| Main menu, options and pause without a layout of their own · Menú principal, opciones y pausa | `NucleusUIPause`, `NucleusUIListScreen`, `NucleusUIScreenStack` | `components/ui/navigation` | Texts, theme and what each choice does |

## World

Examples: [agents/world.md](agents/world.md)

| Need | Use | Folder | The game brings |
| --- | --- | --- | --- |
| Procedural hills, islands and heightmaps · Terreno procedural: colinas, islas y mapas de altura * | `NucleusTerrainGenerator3D`, `NucleusTerrainProfile`, `NucleusTerrainStreamer3D` | `modules/terrain` | Biome, geography and terrain art direction |
| Remove heightmap needle peaks · Quitar picos de un mapa de altura * | `NucleusTerrainHeightmapProcessor` | `modules/terrain` | Physical slope budget and authored source |
| Mask vegetation, danger or building zones · Marcar zonas de vegetación, peligro o construcción * | `NucleusWorldMask3D` | `components/world/fields` | Meaning of each mask channel |
| Scatter rocks, grass and props deterministically · Repartir rocas, hierba y objetos * | `NucleusScatterRegion3D`, `NucleusScatterProfile3D`, `NucleusScatterVariant3D` | `modules/scatter` | Biome frequency and visual assets |
| Stream regions in and out near the player · Cargar y soltar zonas del mundo cerca del jugador * | `NucleusWorldStreamLifecycle`, `NucleusWorldStreamMaterializationBinding` | `components/world/streaming` | Interest distances, retention and world topology |
| Stagger scene construction to avoid spikes · Construir la escena poco a poco para evitar tirones * | `NucleusMaterializationQueue`, `NucleusMaterializationJob` | `core/loading` | What work can be incremental |
| Weather, time of day and world clock · Hora del día, reloj del mundo y luz del cielo * | `NucleusWorldClock`, `NucleusDayPeriodClassifier`, `NucleusDaylightDriver3D`, `NucleusCelestialDriver3D` | `components/world/time` | Weather states, seasons and climate |
| Dynamic light and shadow quality · Calidad de luces y sombras según el equipo * | `NucleusLightQualityController3D`, `NucleusViewportShadowQualityController3D` | `components/world/rendering` | Art direction and platform budgets |
| Footsteps, wet surfaces or impact responses · Pasos e impactos según el suelo * | `NucleusSurfaceResolver3D`, `NucleusSurfaceProfile`, `NucleusSurfaceProvider3D` | `components/world/surfaces` | Surface library, audio and effects |
| Boat flotation or floating objects · Barcos y objetos que flotan * | `NucleusBuoyancy3D` | `components/world/buoyancy` | Wave math, boat steering and tuning |
| Footprints, wakes, rain impacts or temporary marks · Huellas, estelas y marcas temporales * | `NucleusWorldStampBuffer3D`, `NucleusWorldStamp3D` | `components/world/feedback` | Stamp textures, shape and response policy |
| Repeated lightweight surface FX · Muchos efectos ligeros repetidos * | `NucleusTransientSurfaceBatch3D`, `NucleusFxSpawnBudget`, `NucleusLocalFxVolume3D` | `components/world/environment` | Effect spawning and artistic timing |
| Decals that adapt to uneven ground · Marcas y calcomanías sobre suelo irregular * | `NucleusSmartDecal3D` | `components/gameplay/decals` | Materials, duration and placement context |
| Choosing a visual/collision LOD · Niveles de detalle de modelos y materiales * | `NucleusGeometryQualityController3D`, `NucleusMaterialQualityController3D` | `components/world/rendering` | LOD thresholds and hardware targets |
| Place, move or rotate 3D objects during play · Colocar y girar objetos 3D jugando * | `NucleusPlacementSession3D`, `NucleusPlaceable3D`, `NucleusPlacementBrush3D` | `components/gameplay/movement/placement_3d` | Assets, costs, permissions and persistent placement records |
| Build a 2D hex board or query hex neighbors · Tablero hexagonal 2D * | `NucleusHexBoard2D`, `NucleusHexLayout` | `components/world/hex_grid` | Tile assets, turn rules, passability and path costs |
| Build a layered 3D hex board · Tablero hexagonal 3D por capas * | `NucleusHexBoard3D`, `NucleusHexLayout3D` | `components/world/hex_grid` | Meshes, collision, layer rules and persistence |
| Square boards in 2D or 3D · Tablero cuadrado en 2D o 3D * | `NucleusSquareBoard2D`, `NucleusSquareBoard3D`, `NucleusSquareLayout` | `components/world/square_grid` | Tiles, rules and path costs |
| Roads, walls and pipes that follow a path · Caminos, muros y tubos que siguen un trazado * | `NucleusSplineRoad3D`, `NucleusSplinePathProfile3D`, `NucleusSplinePathMeshBuilder3D` | `components/world/spline_paths` | Paths, materials and collision needs |
| Modular pieces that adapt to their neighbors · Piezas modulares que se adaptan a las vecinas * | `NucleusModularRuleSet`, `NucleusModularRule`, `NucleusModularVariantBinding3D` | `components/world/modular_building` | Meshes and building rules |
| Biomes and points of interest · Biomas y lugares de interés * | `NucleusBiomeComposer3D`, `NucleusBiomeProfile3D`, `NucleusPOIPlanner3D` | `modules/integrations/biomes` | Biome look, rarity and landmarks |
| Endless or cached 2D procedural maps · Mapas 2D procedurales, infinitos o por zonas * | `NucleusProceduralGrid2D`, `NucleusProceduralRegionCache2D` | `components/world/procedural` | Tiles, seeds and generation rules |

## Optional modules

Examples: [agents/modules.md](agents/modules.md)

| Need | Use | Folder | The game brings |
| --- | --- | --- | --- |
| Enemy decision utility and path following · Enemigos que deciden y siguen caminos * | `NucleusAIUtilityBrain`, `NucleusAIUtilityOption`, `NucleusNavigationFollower2D`, `NucleusNavigationFollower3D` | `modules/ai` | Behaviors, context scores and factions |
| Carry, stack and equip items · Llevar, apilar y equipar objetos | `NucleusInventory`, `NucleusItemDefinition`, `NucleusEquipment` | `modules/inventory` | Items, slots, restrictions and UX |
| Roll reproducible rewards or procedural drops · Botín y recompensas al azar | `NucleusLootTable`, `NucleusLootRoller`, `NucleusLootEntry` | `modules/loot` | Reward tables, rarity and economy |
| Join LAN or host a multiplayer session · Partida en red local o por internet | `NucleusNetworkHandler`, `NucleusLanDiscovery` | `modules/networking` | Authentication, routing and session policy |
| Reconnect after losing a multiplayer connection · Reconectar tras perder la conexión * | `NucleusNetworkReconnectController`, `NucleusNetworkReconnectPolicy` | `modules/networking/recovery` | Reauthentication and reconciling game state |
| Estimate server simulation time · Estimar el tiempo del servidor * | `NucleusNetworkClockSync` | `modules/networking/clock` | Trusted timestamps and authority |
| Replicate transform, intent and resolved state · Sincronizar movimiento y acciones en red | `NucleusNetworkTransformReplicator2D`, `NucleusNetworkTransformReplicator3D`, `NucleusNetworkIntentChannel` | `modules/networking/replication` | Validation, prediction and combat outcomes |
| Send only spatially relevant entities per peer · Enviar a cada jugador solo lo cercano * | `NucleusNetworkInterestController3D`, `NucleusNetworkInterestGrid3D` | `modules/networking/interest` | Authorization and spawn visibility |
| Support achievements and platform features · Logros y servicios de cada plataforma | `NucleusPlatformService`, `NucleusPlatformProvider` | `modules/platform_services` | Account, store and SDK dependencies |
| Load DLC or data-only community content · Contenido descargable y mods de datos * | `NucleusContentPackManager`, `NucleusDataModPack` | `modules/content_packs` | Content policies and moderation |
| Measure framerate, stutter, memory and work · Medir fotogramas, tirones y memoria * | `NucleusPerformanceSampler`, `NucleusPerformanceProfile`, `NucleusPerformancePanel` | `modules/performance` | Budget, representative workload and decisions |
| Find expensive code sections and frame hitches · Encontrar qué parte del código es lenta * | `NucleusPerformanceSectionProfiler` | `modules/performance` | Instrumented sections and performance targets |
| Reduce update spikes and node churn · Repartir actualizaciones para evitar picos * | `NucleusUpdateScheduler`, `NucleusUIRefreshCoalescer` | `components/gameplay/timing` | Permissible latency and gameplay rules |
| Build safe editor commands · Consola y órdenes de desarrollo * | `NucleusDevelopmentCommand`, `NucleusDevelopmentCommandRegistry`, `NucleusDevelopmentCommandPalette` | `modules/development_tools` | Permitted operations and trust |
| Validate a PackedScene before editor placement · Revisar una escena antes de colocarla * | `NucleusPackedScenePreflight` | `modules/development_tools/validation` | Shape compatibility and authored metadata |
| Communicate across distant independent systems · Comunicar sistemas lejanos e independientes * | `NucleusEventBus` | `modules/event_bus` | Event semantics and ownership |
| Capture stable world flags and state · Recordar cómo quedó el mundo * | `NucleusWorldStateService`, `NucleusPropertyStateAdapter`, `NucleusWorldEntity` | `modules/world_state` | What the world must remember |
| Break meshes into pieces · Romper objetos en pedazos * | `NucleusDestructibleMesh3D`, `NucleusFractureProfile3D` | `modules/destruction` | When it breaks, debris budget and sound |
| Phone permissions and orientation · Permisos y orientación en el móvil * | `NucleusMobileOrientationPolicy`, `NucleusMobilePermissions` | `modules/mobile` | Which permissions and why |
| Test a game and take its pictures · Probar el juego y hacer capturas * | `NucleusTestCase`, `NucleusTestRunner`, `NucleusCaptureRunner` | `modules/testing` | What is tested and how each shot is prepared |
