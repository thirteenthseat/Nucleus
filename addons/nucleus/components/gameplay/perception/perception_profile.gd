class_name NucleusPerceptionProfile
extends Resource
## How sharp an enemy is. Shared between enemies and never changed while playing.

@export_group("Certainty")
## Seconds in plain sight until it is sure.
@export_range(0.01, 60.0, 0.01, "or_greater") var notice_seconds: float = 0.7
## Seconds from being sure to losing track, once nothing is perceived.
@export_range(0.01, 60.0, 0.01, "or_greater") var forget_seconds: float = 2.2
## Certainty, from 0 to 1, at which it suspects.
@export_range(0.01, 1.0, 0.01) var suspicion_at: float = 0.35
## Seconds that a suspicion lasts after fading. They start again while it gets closer to the place,
## so they are the time to look around there.
@export_range(0.0, 600.0, 0.1, "or_greater") var suspicion_seconds: float = 4.0
## Seconds of search after losing track. They also start again on the way.
@export_range(0.0, 600.0, 0.1, "or_greater") var search_seconds: float = 15.0

@export_group("Sight")
## Distance at which sight is weakest. 0 sees equally at any distance. The limit itself belongs to
## the filters of the targeting agent.
@export_range(0.0, 100000.0, 0.1, "or_greater") var sight_distance: float = 0.0
## Strength of sight at that distance: 0.25 takes four times longer to notice.
@export_range(0.01, 1.0, 0.01) var strength_at_limit: float = 0.25

@export_group("Hearing")
## Multiplies how far noises reach. 0 is deaf.
@export_range(0.0, 10.0, 0.01, "or_greater") var hearing: float = 1.0
## Physics layers of the walls that muffle, in 2D or 3D. None: walls do not count.
@export_flags_3d_physics var wall_mask: int = 0
## Share of the reach that is left behind a wall.
@export_range(0.0, 1.0, 0.01) var through_walls: float = 0.5
## Noises with any of these tags are ignored, such as those of its own kind.
@export var ignored_noise_tags: Array[StringName] = []
