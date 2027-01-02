extends "res://tests/headless/test_case.gd"

const Rig := preload("res://tests/fixtures/humanoid_rig.gd")
const Z_UP := Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0))


func run() -> Dictionary:
	_test_names_of_two_tools()
	_test_map_by_hand_wins()
	_test_helpers_and_odd_names()
	_test_body_frame()
	_test_clip_moves_another_body()
	_test_clip_keeps_its_data()
	_test_ground_speed()
	_test_bodies_that_do_not_fit()
	_test_library_setup()
	_test_library_setup_keeps_the_rest()
	_test_modifiers_warn()
	return finish()


func _test_names_of_two_tools() -> void:
	for names: Dictionary[String, String] in [Rig.UNREAL, Rig.MIXAMO]:
		var skeleton := Rig.build(names, true)
		var found := NucleusHumanoidBoneMap3D.suggest(skeleton)
		expect_true(
			NucleusHumanoidBoneMap3D.get_missing_bones(skeleton, found).is_empty(),
			"Usual names give all the needed bones: %s." % names["Hips"],
		)
		expect_equal(found.get_skeleton_bone_name(&"Spine"), StringName(names["Spine"]),
			"The torso is read from the hierarchy.")
		expect_equal(found.get_skeleton_bone_name(&"Chest"), StringName(names["Chest"]),
			"Its last bone is the chest.")
		skeleton.free()


func _test_map_by_hand_wins() -> void:
	var skeleton := Rig.build(Rig.UNREAL, true)
	skeleton.add_bone("weird")
	var authored := BoneMap.new()
	authored.profile = SkeletonProfileHumanoid.new()
	authored.set_skeleton_bone_name(&"Head", &"weird")
	authored.set_skeleton_bone_name(&"LeftHand", &"not_there")
	var found := NucleusHumanoidBoneMap3D.suggest(skeleton, authored)
	expect_equal(found.get_skeleton_bone_name(&"Head"), &"weird", "What the author says stays.")
	expect_equal(found.get_skeleton_bone_name(&"LeftHand"), &"hand_l",
		"A bone that does not exist is looked for again.")
	skeleton.free()


func _test_helpers_and_odd_names() -> void:
	var skeleton := Skeleton3D.new()
	var last := -1

	for bone_name: String in ["Bip_L_Hip_Joint", "Bip_L_Knee_Joint", "foot_l", "foot_twist_l"]:
		var bone := skeleton.add_bone(bone_name)
		skeleton.set_bone_parent(bone, last)
		last = bone

	var found := NucleusHumanoidBoneMap3D.suggest(skeleton)
	expect_equal(found.get_skeleton_bone_name(&"LeftFoot"), &"foot_l", "A helper is not a foot.")
	expect_equal(found.get_skeleton_bone_name(&"LeftUpperLeg"), &"Bip_L_Hip_Joint",
		"Unknown names of a leg come from its chain.")
	expect_equal(NucleusHumanoidBoneMap3D.get_side("Arm.R"), 1, "A letter gives the side.")
	expect_equal(NucleusHumanoidBoneMap3D.get_side("Collar"), 0, "Not any letter.")
	expect_true(NucleusHumanoidBoneMap3D.suggest(null) != null, "No skeleton is no crash.")
	skeleton.free()


func _test_body_frame() -> void:
	var skeleton := Rig.build(Rig.MIXAMO, true, 100.0, Z_UP)
	var found := NucleusHumanoidBoneMap3D.suggest(skeleton)
	expect_true(
		NucleusHumanoidBoneMap3D.get_body_frame(skeleton, found).is_equal_approx(Z_UP),
		"The body tells its own axes, whatever those of the file.",
	)
	expect_true(
		is_zero_approx(
			NucleusHumanoidBoneMap3D.get_body_frame(skeleton, BoneMap.new()).determinant()
		),
		"Without bones there are no axes.",
	)
	skeleton.free()


func _test_clip_moves_another_body() -> void:
	var source := Rig.build(Rig.UNREAL, true)
	# Everything differs: names, rest pose, units and axes.
	var target := Rig.build(Rig.MIXAMO, false, 100.0, Z_UP)
	var retargeter := NucleusAnimationRetargeter3D.new()
	expect_true(retargeter.setup(source, target), "Two humanoids can share clips.")
	attach_test_node(source)
	attach_test_node(target)
	expect_equal(retargeter.get_linked_bone_count(), 17, "Each bone has its pair.")
	var clip := _build_clip()
	var result := retargeter.retarget(clip, ^"Skeleton3D")
	var worst := 0.0
	var fall := 0.0

	for step: int in 11:
		var time := step * 0.1
		_pose(source, clip, time)
		_pose(target, result, time)

		for pair: Array in [
			["UpperArm", "LowerArm"], ["LowerArm", "Hand"],
			["UpperLeg", "LowerLeg"], ["LowerLeg", "Foot"],
		]:
			for side: int in 2:
				var tag: String = ["l", "r"][side]
				var long_tag: String = ["Left", "Right"][side]
				worst = maxf(worst, _direction(
					source, Rig.UNREAL[pair[0]] % tag, Rig.UNREAL[pair[1]] % tag
				).angle_to(_direction(
					target, Rig.MIXAMO[pair[0]] % long_tag, Rig.MIXAMO[pair[1]] % long_tag
				)))

		fall = maxf(fall, absf(_height(source, "pelvis") - _height(target, "mixamorig_Hips")))

	expect_true(worst < deg_to_rad(0.5), "The limbs point the same way: %s." % worst)
	expect_true(fall < 0.002, "The hips go up and down the same: %s." % fall)
	free_test_node(source)
	free_test_node(target)


func _test_clip_keeps_its_data() -> void:
	var source := Rig.build(Rig.UNREAL, true)
	var target := Rig.build(Rig.MIXAMO, false)
	var retargeter := NucleusAnimationRetargeter3D.new()
	retargeter.setup(source, target)
	var clip := _build_clip()
	clip.add_marker(&"hit", 0.4)
	var result := retargeter.retarget(clip, ^"Body/Skeleton3D")
	expect_float(result.length, clip.length, "Same length.")
	expect_equal(result.loop_mode, clip.loop_mode, "Same loop.")
	expect_float(result.get_marker_time(&"hit"), 0.4, "Same markers.")
	expect_equal(result.track_get_path(0).get_concatenated_names(), &"Body/Skeleton3D",
		"The tracks go to the skeleton of the character.")
	var keys := 0

	for track: int in result.get_track_count():
		keys += result.track_get_key_count(track)

	retargeter.key_tolerance = 0.0
	var whole := retargeter.retarget(clip, ^"Body/Skeleton3D")
	var all_keys := 0

	for track: int in whole.get_track_count():
		all_keys += whole.track_get_key_count(track)

	expect_true(keys < all_keys, "Keys that say nothing are removed: %d of %d." % [keys, all_keys])
	expect_true(retargeter.retarget(null, ^"") == null, "No clip, no result.")
	source.free()
	target.free()


func _test_ground_speed() -> void:
	var source := Rig.build(Rig.UNREAL, true)
	var target := Rig.build(Rig.MIXAMO, true, 100.0, Z_UP)
	var retargeter := NucleusAnimationRetargeter3D.new()
	retargeter.setup(source, target)
	attach_test_node(target)
	var clip := Animation.new()
	clip.length = 1.0

	for side: int in 2:
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, "Skeleton3D:thigh_%s" % ["l", "r"][side])
		var rest := source.get_bone_rest(source.find_bone("thigh_%s" % ["l", "r"][side]))

		for key: int in 21:
			var angle := sin(key / 20.0 * TAU + side * PI) * 0.4
			clip.rotation_track_insert_key(
				track, key / 20.0, Quaternion(Vector3.RIGHT, angle) * rest.basis.get_rotation_quaternion()
			)

		# The knee bends while the leg goes ahead, or both feet would push the floor.
		track = clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, "Skeleton3D:calf_%s" % ["l", "r"][side])

		for key: int in 21:
			var ahead := maxf(cos(key / 20.0 * TAU + side * PI), 0.0)
			clip.rotation_track_insert_key(track, key / 20.0, Quaternion(Vector3.RIGHT, ahead))

	var speed := retargeter.measure_ground_speed(clip)
	# A straight leg that passes below the hips: turn per second by its length.
	expect_true(absf(absf(speed) - 0.4 * TAU * 0.93) < 0.3, "Speed of the stride: %s." % speed)
	expect_float(retargeter.measure_ground_speed(_build_still_clip()), 0.0,
		"A body that stands does not ask for speed.")
	source.free()
	free_test_node(target)


func _test_bodies_that_do_not_fit() -> void:
	var source := Rig.build(Rig.UNREAL, true)
	var spider := Skeleton3D.new()
	spider.add_bone("abdomen")
	var retargeter := NucleusAnimationRetargeter3D.new()
	expect_false(retargeter.setup(source, spider), "A spider is not a humanoid.")
	expect_true("LeftFoot" in " ".join(retargeter.get_problems()), "It says which bones.")
	expect_true(retargeter.retarget(_build_clip(), ^"") == null, "And does not bake.")
	expect_false(retargeter.setup(null, source), "No skeleton is a reason too.")
	expect_true(retargeter.setup(source, source), "The same object works after a failure.")
	source.free()
	spider.free()


func _test_library_setup() -> void:
	var character := _build_character()
	var setup := character.get_node("Setup") as NucleusAnimationLibrarySetup3D
	expect_true(setup.check().is_empty(), "Everything has a pair: %s." % setup.check())
	var library := setup.bake()
	var player := setup.animation_player
	expect_true(player.has_animation(&"shared/wave"), "The clip can be played.")
	expect_equal(library.get_animation(&"wave").track_get_path(0).get_concatenated_names(),
		&"Skeleton3D", "From the root of the player.")
	setup.clips = [&"none"]
	setup.bake()
	expect_false(player.has_animation(&"shared/wave"), "Baking again replaces what it baked.")
	character.free()


func _test_library_setup_keeps_the_rest() -> void:
	var character := _build_character()
	var setup := character.get_node("Setup") as NucleusAnimationLibrarySetup3D
	setup.animation_player.add_animation_library(&"own", AnimationLibrary.new())
	expect_false(setup.animation_player.get_animation_library(&"own").has_meta(
		&"nucleus_retargeted"), "A library of the author has no mark.")
	expect_true(setup._is_ours(&"missing"), "A free name can be used.")
	expect_false(setup._is_ours(&"own"), "That of the author cannot.")
	setup.source_scene = null
	expect_equal(setup.check().size(), 1, "What is missing is said.")
	character.free()


func _test_modifiers_warn() -> void:
	for modifier: SkeletonModifier3D in [
		NucleusFootPlacement3D.new(), NucleusHandReach3D.new(), NucleusHeadLook3D.new(),
		NucleusPoseSmoother3D.new(), NucleusForearmTwist3D.new(), NucleusSpringBones3D.new(),
	]:
		expect_false(modifier._get_configuration_warnings().is_empty(),
			"It says that it has to hang from a skeleton.")
		expect_false(modifier.call(&"rebuild"), "And does nothing without one.")
		modifier.free()


func _build_character() -> Node3D:
	var model := Node3D.new()
	var skeleton := Rig.build(Rig.UNREAL, true)
	var player := AnimationPlayer.new()
	var library := AnimationLibrary.new()
	library.add_animation(&"wave", _build_clip())
	player.add_animation_library(&"", library)

	for node: Node in [skeleton, player]:
		model.add_child(node)
		node.owner = model

	var scene := PackedScene.new()
	scene.pack(model)
	model.free()

	var character := Node3D.new()
	var body := Rig.build(Rig.MIXAMO, false)
	var own_player := AnimationPlayer.new()
	var setup := NucleusAnimationLibrarySetup3D.new()
	setup.name = "Setup"
	character.add_child(body)
	character.add_child(own_player)
	character.add_child(setup)
	setup.source_scene = scene
	setup.skeleton = body
	setup.animation_player = own_player
	return character


func _build_still_clip() -> Animation:
	var clip := Animation.new()
	clip.length = 1.0
	return clip


## Lifts an arm, moves the legs and lowers the hips.
func _build_clip() -> Animation:
	var source := Rig.build(Rig.UNREAL, true)
	var clip := Animation.new()
	clip.length = 1.0
	clip.loop_mode = Animation.LOOP_LINEAR

	for bone_name: String in ["upperarm_l", "lowerarm_l", "thigh_r", "calf_r", "hand_r"]:
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, "Skeleton3D:%s" % bone_name)
		var rest := source.get_bone_rest(source.find_bone(bone_name)).basis.get_rotation_quaternion()
		clip.rotation_track_insert_key(track, 0.0, rest)
		clip.rotation_track_insert_key(
			track, 0.5, rest * Quaternion(Vector3(0.3, 0.2, 1.0).normalized(), 0.9)
		)
		clip.rotation_track_insert_key(track, 1.0, rest)

	var hips := clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(hips, "Skeleton3D:pelvis")
	clip.position_track_insert_key(hips, 0.0, Vector3(0, 0.95, 0))
	clip.position_track_insert_key(hips, 0.5, Vector3(0.1, 0.7, 0.05))
	clip.position_track_insert_key(hips, 1.0, Vector3(0, 0.95, 0))
	source.free()
	return clip


func _pose(skeleton: Skeleton3D, clip: Animation, time: float) -> void:
	skeleton.reset_bone_poses()

	for track: int in clip.get_track_count():
		var bone := skeleton.find_bone(clip.track_get_path(track).get_concatenated_subnames())

		if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			skeleton.set_bone_pose_rotation(bone, clip.rotation_track_interpolate(track, time))
		else:
			skeleton.set_bone_pose_position(bone, clip.position_track_interpolate(track, time))

	skeleton.force_update_all_bone_transforms()


func _place(skeleton: Skeleton3D, bone_name: String) -> Vector3:
	return skeleton.transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone_name)).origin


func _direction(skeleton: Skeleton3D, from: String, to: String) -> Vector3:
	return (_place(skeleton, to) - _place(skeleton, from)).normalized()


func _height(skeleton: Skeleton3D, bone_name: String) -> float:
	return _place(skeleton, bone_name).y
