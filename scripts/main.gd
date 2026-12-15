extends Node2D
## レベルを構築し、ゲーム状態（スコア、残機、HUD、クリア・ゲームオーバー）を管理する。

const SPAWN := Vector2(120, 479.5)
const GROUND_TOP := 600.0
const KILL_Y := 720.0
# 中景の見かけスクロール速度の上限(近景の画面上移動量に対する比)。中景として遅いことを担保する。
const MIDGROUND_SCROLL_FACTOR := 0.90
# 中景の見かけスクロール速度の下限(同じく近景比)。これを下回ると建物群が動いて見えない。
const MIDGROUND_SCROLL_MIN_FACTOR := 0.25
const MIDGROUND_BATTLEFIELD_SCENE := preload("res://assets/background/3d/battlefield_env.glb")
const MIDGROUND_3D_VIEWPORT_SIZE := Vector2i(1280, 720)
const MIDGROUND_3D_CAMERA_FOV := 24.0
# 城壁(z≈-130)へ向かって注視点方向に約20%進めた位置。見方向は従来と同一で、建物と城壁が大きく見える。
const MIDGROUND_3D_CAMERA_POSITION := Vector3(22.6, 17.9, 21.2)
const MIDGROUND_3D_CAMERA_TARGET := Vector3(73.0, 1.5, -86.0)
# プレイヤー移動あたりの3Dカメラのx移動量。0.05で目標深度の見かけ移動量は近景の約64%となり、
# 城壁手前の建物群が左右に通り過ぎる、中景にふさわしい視差が出る。
const MIDGROUND_3D_CAMERA_SCROLL_RATIO := 0.05
const MIDGROUND_BATTLEFIELD_START_X := 44.0
const MIDGROUND_BATTLEFIELD_SPACING := 102.0
const MIDGROUND_BATTLEFIELD_INSTANCE_COUNT := 4
const MIDGROUND_CITY_WALL_LENGTH := 360.6
const GROUND_GRASS_TEXTURE := preload("res://assets/background/ground/grass_40x40_seamless.png")
const GROUND_SOIL_TEXTURE := preload("res://assets/background/ground/soil_40x40_seamless.png")

# [x_start, x_end] の地面区間（上面は GROUND_TOP）。
const GROUND_SEGS: Array = [
	[0, 1000],
	[1140, 2100],
	[2260, 3020],
	[3340, 4400],
]
# [x, y_top, width, height] のブロック、浮遊足場、階段。
const BLOCKS: Array = [
	[1600, 540, 160, 60],   # raised block (coins on top)
	[2400, 520, 200, 20],   # floating platform
	[2700, 520, 200, 20],   # floating platform
	[3000, 570, 80, 30],
	[3080, 540, 80, 60],
	[3160, 510, 80, 90],
]
const COINS: Array = [
	Vector2(360, 556), Vector2(430, 556), Vector2(500, 556),
	Vector2(1055, 470),
	Vector2(1660, 496), Vector2(1720, 496),
	Vector2(2175, 470),
	Vector2(2460, 476), Vector2(2540, 476),
	Vector2(2760, 476), Vector2(2840, 476),
	Vector2(3100, 466), Vector2(3150, 466),
	Vector2(3560, 556), Vector2(3630, 556), Vector2(3700, 556),
	Vector2(4000, 556),
]
const ENEMIES: Array = [
	Vector2(760, 544),
	Vector2(1500, 544),
	Vector2(1820, 544),
	Vector2(3400, 544),
	Vector2(3900, 544),
]

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const ENEMY_SCENE := preload("res://scenes/enemy.tscn")
const COIN_SCENE := preload("res://scenes/coin.tscn")
const DISTANT_SKY_TEXTURE := preload("res://assets/background/guruguruppoi_enkei02.png")
# ローカル専用のBGM素材(Git管理外)。素材が無い場合は無音で続行する。
const BGM_PATH := "res://assets/bgm/from_tohogenkyoku_silent_town01.mp3"
const BGM_VOLUME_DB := -8.0

enum GameState { PLAYING, GAME_OVER, CLEAR }

var state: int = GameState.PLAYING
var score := 0
var coin_count := 0
var lives := 3

var world: Node2D
var bgm_player: AudioStreamPlayer
var player: CharacterBody2D
var score_label: Label
var coin_label: Label
var lives_label: Label
var hp_bar: ProgressBar
var hp_label: Label
var message_label: Label
var sub_label: Label
var hitbox_debug_label: Label
var distant_sky: TextureRect
var midground_layer: Node2D
var midground_viewport: SubViewport
var midground_camera_3d: Camera3D
var midground_camera_origin := Vector2.ZERO
var hitbox_debug_enabled := false

var _test_mode := false
var _test_frame := 0
var _test_ok := true
var _test_camera_origin := Vector2.ZERO
var _test_midground_origin := Vector2.ZERO
var _test_midground_y_origin := 0.0
var _test_midground_3d_camera_origin := Vector3.ZERO
var _test_midground_near_projection := Vector2.ZERO
var _test_midground_far_projection := Vector2.ZERO
var _attack_overlap_test_enemy: Node2D
var _attack_overlap_test_hp := 0
var _attack_overlap_test_pending := false
# 攻撃重なりテスト中の攻撃で敵が死亡演出に入るため、テスト前の死亡状態を退避する。
var _attack_overlap_test_enemy_dead_before := false
var _attack_overlap_test_enemy_death_frame_before := -1
var _test_shutdown_pending := false
var _camera_shake_phase := 0
var _debug_screenshot: Node

const HIT_STOP_CAMERA_SHAKE_OFFSET := Vector2(3.0, 2.0)


func _ready() -> void:
	_test_mode = OS.get_cmdline_args().has("test") or OS.get_cmdline_user_args().has("test")

	_setup_bgm()
	_build_background()
	_build_hud()

	world = Node2D.new()
	world.name = "World"
	world.z_index = 0
	add_child(world)

	_build_terrain()
	_build_flag()
	_build_items()

	player = PLAYER_SCENE.instantiate()
	world.add_child(player)
	player.position = SPAWN
	player.died.connect(_on_player_died)
	player.hp_changed.connect(_on_player_hp_changed)
	var camera := player.get_node_or_null("Camera2D") as Camera2D
	if camera != null:
		midground_camera_origin = camera.get_screen_center_position()
		_fit_midground_to_screen(camera)

	_update_hud()
	_intro()
	_setup_debug_screenshot()


func _setup_debug_screenshot() -> void:
	if not OS.get_cmdline_args().has("--capture-screen") and not OS.get_cmdline_user_args().has("--capture-screen"):
		return
	var screenshot_script := load("res://scripts/debug_screenshot.gd") as Script
	if screenshot_script == null:
		push_error("Debug screenshot script could not be loaded")
		return
	_debug_screenshot = Node.new()
	_debug_screenshot.name = "DebugScreenshot"
	_debug_screenshot.set_script(screenshot_script)
	add_child(_debug_screenshot)


# ---------------------------------------------------------------- 背景

func _build_background() -> void:
	var bg := Node2D.new()
	bg.name = "Background"
	add_child(bg)

	var distant_sky_layer := CanvasLayer.new()
	distant_sky_layer.name = "DistantSkyLayer"
	distant_sky_layer.layer = -10
	add_child(distant_sky_layer)

	distant_sky = TextureRect.new()
	distant_sky.name = "DistantSky"
	distant_sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	distant_sky.texture = DISTANT_SKY_TEXTURE
	distant_sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	distant_sky.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	distant_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	distant_sky_layer.add_child(distant_sky)

	var parallax := ParallaxBackground.new()
	parallax.name = "ParallaxBackground"
	bg.add_child(parallax)

	var hills := ParallaxLayer.new()
	hills.motion_scale = Vector2(0.5, 0.5)
	parallax.add_child(hills)
	for cx in [500.0, 1400.0, 2300.0, 3200.0, 4100.0]:
		var hill := Polygon2D.new()
		hill.polygon = _hill_poly(cx, 700.0, 760.0, 260.0)
		hill.color = Color(0.5, 0.78, 0.5)
		hills.add_child(hill)

	_build_midground_battlefield(bg)

	var clouds := ParallaxLayer.new()
	clouds.name = "Clouds"
	clouds.motion_scale = Vector2(0.3, 0.3)
	parallax.add_child(clouds)
	var cloud_specs: Array = [
		[300, 150, 1.0], [1100, 100, 0.8], [1900, 180, 1.2],
		[2800, 120, 0.9], [3600, 160, 1.1],
	]
	for c in cloud_specs:
		var cloud := Polygon2D.new()
		cloud.polygon = _cloud_poly(float(c[0]), float(c[1]), float(c[2]))
		cloud.color = Color(1.0, 1.0, 1.0, 0.92)
		clouds.add_child(cloud)


func _build_midground_battlefield(parent: Node2D) -> void:
	midground_layer = Node2D.new()
	midground_layer.name = "MidgroundBattlefield"
	midground_layer.z_index = -1
	parent.add_child(midground_layer)

	midground_viewport = SubViewport.new()
	midground_viewport.name = "BattlefieldViewport"
	midground_viewport.size = MIDGROUND_3D_VIEWPORT_SIZE
	midground_viewport.transparent_bg = true
	midground_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	midground_viewport.world_3d = World3D.new()
	midground_layer.add_child(midground_viewport)
	var ground_material := _make_battlefield_ground_material()
	var wall_material := _make_battlefield_wall_material()

	for scene_index in MIDGROUND_BATTLEFIELD_INSTANCE_COUNT:
		var battlefield := MIDGROUND_BATTLEFIELD_SCENE.instantiate()
		battlefield.name = "BattlefieldEnvironment%d" % scene_index
		battlefield.position.x = MIDGROUND_BATTLEFIELD_START_X + float(scene_index) * MIDGROUND_BATTLEFIELD_SPACING
		midground_viewport.add_child(battlefield)

		var ground := battlefield.get_node_or_null("Ground") as MeshInstance3D
		if ground != null:
			if scene_index == 0:
				ground.scale.x = 1.6
				ground.scale.z = 0.31
				ground.position.z = -53.0
			else:
				ground.visible = false
			ground.material_override = ground_material

		var city_wall := battlefield.get_node_or_null("CityWall") as MeshInstance3D
		if city_wall != null:
			city_wall.visible = scene_index == 0
			if scene_index == 0:
				city_wall.scale.y = 0.55
				city_wall.material_override = wall_material

	var wall_tail := MIDGROUND_BATTLEFIELD_SCENE.instantiate()
	wall_tail.name = "BattlefieldWallTail"
	wall_tail.position.x = MIDGROUND_BATTLEFIELD_START_X + MIDGROUND_CITY_WALL_LENGTH
	midground_viewport.add_child(wall_tail)
	for child in wall_tail.get_children():
		child.visible = child.name == "CityWall"
	var wall_tail_mesh := wall_tail.get_node_or_null("CityWall") as MeshInstance3D
	if wall_tail_mesh != null:
		wall_tail_mesh.scale.y = 0.55
		wall_tail_mesh.material_override = wall_material

	var world_environment := WorldEnvironment.new()
	world_environment.name = "BattlefieldWorldEnvironment"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.0, 0.0, 0.0, 0.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.72, 0.76, 0.82)
	environment.ambient_light_energy = 0.8
	world_environment.environment = environment
	midground_viewport.add_child(world_environment)

	var sunlight := DirectionalLight3D.new()
	sunlight.name = "BattlefieldSunlight"
	sunlight.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
	sunlight.light_energy = 1.2
	sunlight.shadow_enabled = false
	midground_viewport.add_child(sunlight)

	midground_camera_3d = Camera3D.new()
	midground_camera_3d.name = "BattlefieldCamera"
	midground_camera_3d.projection = Camera3D.PROJECTION_PERSPECTIVE
	midground_camera_3d.fov = MIDGROUND_3D_CAMERA_FOV
	midground_camera_3d.position = MIDGROUND_3D_CAMERA_POSITION
	midground_viewport.add_child(midground_camera_3d)
	midground_camera_3d.look_at(MIDGROUND_3D_CAMERA_TARGET, Vector3.UP)
	midground_camera_3d.current = true

	var battlefield_display := Sprite2D.new()
	battlefield_display.name = "BattlefieldDisplay"
	battlefield_display.texture = midground_viewport.get_texture()
	battlefield_display.centered = false
	battlefield_display.material = _make_midground_edge_material()
	midground_layer.add_child(battlefield_display)


# 中景画像の左右端を透明にし、ビューポート境界が四角く見えるのを防ぐ。
func _make_midground_edge_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;

void fragment() {
	COLOR = texture(TEXTURE, UV) * COLOR;
	float left_fade = smoothstep(0.0, 0.075, UV.x);
	float right_fade = 1.0 - smoothstep(0.925, 1.0, UV.x);
	COLOR.a *= left_fade * right_fade;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


# 中景の土を、繰り返し模様が目立たない連続ノイズで描画する。
func _make_battlefield_ground_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
varying vec3 world_position;

float hash_value(vec2 point) {
	point = fract(point * vec2(123.34, 456.21));
	point += dot(point, point + 45.32);
	return fract(point.x * point.y);
}

float value_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 local = fract(point);
	local = local * local * (3.0 - 2.0 * local);
	float lower = mix(hash_value(cell), hash_value(cell + vec2(1.0, 0.0)), local.x);
	float upper = mix(hash_value(cell + vec2(0.0, 1.0)), hash_value(cell + vec2(1.0, 1.0)), local.x);
	return mix(lower, upper, local.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 ground_position = world_position.xz;
	float broad = value_noise(ground_position * 0.035);
	float detail = value_noise(ground_position * 0.18);
	float grain = hash_value(floor(ground_position * 1.4));
	float shade = 0.84 + broad * 0.22 + detail * 0.08 + grain * 0.035;
	ALBEDO = vec3(0.35, 0.265, 0.18) * shade;
	ROUGHNESS = 0.98;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


# 城壁に石材の目地と控えめな色むらを付ける。
func _make_battlefield_wall_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
varying vec3 world_position;

float hash_value(vec2 point) {
	point = fract(point * vec2(127.1, 311.7));
	point += dot(point, point + 19.19);
	return fract(point.x * point.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float row = floor(world_position.y / 2.4);
	float stagger = mod(row, 2.0) * 0.5;
	vec2 block = vec2(world_position.x / 9.0 + stagger, world_position.y / 2.4);
	vec2 local = fract(block);
	float vertical_joint = max(step(local.x, 0.035), step(0.965, local.x));
	float horizontal_joint = max(step(local.y, 0.05), step(0.95, local.y));
	float joint = max(vertical_joint, horizontal_joint);
	float variation = hash_value(floor(block)) * 0.12;
	vec3 stone = vec3(0.43, 0.405, 0.36) * (0.90 + variation);
	vec3 mortar = vec3(0.27, 0.255, 0.23);
	ALBEDO = mix(stone, mortar, joint);
	ROUGHNESS = 0.94;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


func _fit_midground_to_screen(camera: Camera2D) -> void:
	var screen_bottom := camera.get_screen_center_position().y + get_viewport_rect().size.y * 0.5 / camera.zoom.y
	midground_layer.position.y = screen_bottom - GROUND_TOP
	var display := midground_layer.get_node_or_null("BattlefieldDisplay") as Sprite2D
	if display != null and display.texture != null:
		var target_size := Vector2(
			get_viewport_rect().size.x / camera.zoom.x,
			screen_bottom - midground_layer.position.y
		)
		display.scale = Vector2(
			target_size.x / 1280.0,
			target_size.y / display.texture.get_height()
		)


func _hill_poly(_cx: float, base_y: float, w: float, h: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 16
	for i in n + 1:
		var t := float(i) / float(n)
		pts.append(Vector2(-w * 0.5 + w * t, -h * sin(PI * t)))
	pts.append(Vector2(w * 0.5, base_y))
	pts.append(Vector2(-w * 0.5, base_y))
	return pts


func _cloud_poly(cx: float, cy: float, s: float) -> PackedVector2Array:
	var base := [
		Vector2(-70, 0), Vector2(-68, -12), Vector2(-52, -20), Vector2(-30, -26),
		Vector2(-10, -34), Vector2(10, -30), Vector2(30, -28), Vector2(50, -18),
		Vector2(66, -10), Vector2(70, 0),
	]
	var pts := PackedVector2Array()
	for p in base:
		pts.append(Vector2(cx, cy) + p * s)
	return pts


func _circle_poly(cx: float, cy: float, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 12
	for i in n:
		var a := TAU * float(i) / float(n)
		pts.append(Vector2(cx + cos(a) * r, cy + sin(a) * r))
	return pts

# ------------------------------------------------------------------- 地形

func _build_terrain() -> void:
	for seg in GROUND_SEGS:
		_add_slab(Vector2(float(seg[0]), GROUND_TOP), Vector2(float(seg[1]) - float(seg[0]), 200), true)
	for b in BLOCKS:
		_add_slab(Vector2(float(b[0]), float(b[1])), Vector2(float(b[2]), float(b[3])), false)
	_add_wall(Vector2(-100, 100), Vector2(80, 660))
	_add_wall(Vector2(4420, 100), Vector2(80, 660))


func _add_slab(pos: Vector2, size: Vector2, is_ground: bool) -> void:
	var body := StaticBody2D.new()
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	cs.shape = shape
	cs.position = size * 0.5
	body.add_child(cs)

	var grass_height := minf(40.0, size.y)
	_add_tiled_texture(body, GROUND_GRASS_TEXTURE, Rect2(0.0, 0.0, size.x, grass_height))
	if size.y > grass_height:
		_add_tiled_texture(body, GROUND_SOIL_TEXTURE, Rect2(0.0, grass_height, size.x, size.y - grass_height))

	world.add_child(body)


func _add_tiled_texture(parent: Node2D, texture: Texture2D, rect: Rect2) -> void:
	var tile := Sprite2D.new()
	tile.texture = texture
	tile.centered = false
	tile.position = rect.position
	tile.region_enabled = true
	tile.region_rect = Rect2(0.0, 0.0, rect.size.x, rect.size.y)
	tile.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	parent.add_child(tile)


func _add_wall(pos: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	cs.shape = shape
	cs.position = size * 0.5
	body.add_child(cs)
	world.add_child(body)


func _build_flag() -> void:
	var flag := Node2D.new()
	flag.name = "Flag"
	flag.position = Vector2(4183, 600)
	world.add_child(flag)

	var pole := Polygon2D.new()
	pole.polygon = PackedVector2Array([
		Vector2(-3, 0), Vector2(3, 0), Vector2(3, -140), Vector2(-3, -140)
	])
	pole.color = Color(0.75, 0.78, 0.82)
	flag.add_child(pole)

	var ball := Polygon2D.new()
	ball.polygon = _circle_poly(0.0, -144.0, 7.0)
	ball.color = Color(1.0, 0.8, 0.25)
	flag.add_child(ball)

	var cloth := Polygon2D.new()
	cloth.polygon = PackedVector2Array([
		Vector2(3, -132), Vector2(48, -116), Vector2(3, -98)
	])
	cloth.color = Color(0.2, 0.65, 0.3)
	flag.add_child(cloth)

	var goal := Area2D.new()
	goal.name = "Goal"
	goal.position = Vector2(4187, 470)
	goal.collision_layer = 16
	goal.collision_mask = 2
	var gcs := CollisionShape2D.new()
	var gshape := RectangleShape2D.new()
	gshape.size = Vector2(110, 200)
	gcs.shape = gshape
	goal.add_child(gcs)
	goal.body_entered.connect(_on_goal_body_entered)
	world.add_child(goal)


func _build_items() -> void:
	for c in COINS:
		var coin := COIN_SCENE.instantiate()
		coin.position = c
		coin.collected.connect(_on_coin_collected)
		world.add_child(coin)

	for e in ENEMIES:
		var enemy := ENEMY_SCENE.instantiate()
		enemy.position = e
		enemy.stomped.connect(_on_enemy_stomped)
		world.add_child(enemy)

# ----------------------------------------------------------------------- hud

func _build_hud() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)

	var bar := HBoxContainer.new()
	bar.position = Vector2(16, 8)
	bar.add_theme_constant_override("separation", 28)
	hud.add_child(bar)

	score_label = _make_label(22, Color(1, 1, 1, 0.95))
	bar.add_child(score_label)
	coin_label = _make_label(22, Color(1, 0.85, 0.3, 0.95))
	bar.add_child(coin_label)
	lives_label = _make_label(22, Color(1, 0.5, 0.45, 0.95))
	bar.add_child(lives_label)

	var hp_title := _make_label(22, Color(1, 1, 1, 0.95))
	hp_title.text = "HP"
	bar.add_child(hp_title)
	hp_bar = ProgressBar.new()
	hp_bar.name = "PlayerHPBar"
	hp_bar.custom_minimum_size = Vector2(220, 24)
	hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_bar.show_percentage = false
	hp_bar.add_theme_stylebox_override("background", _make_bar_style(Color(0.12, 0.08, 0.08, 0.9), 6))
	hp_bar.add_theme_stylebox_override("fill", _make_bar_style(Color(0.2, 0.82, 0.25), 6))
	bar.add_child(hp_bar)
	hp_label = _make_label(22, Color(1, 1, 1, 0.95))
	bar.add_child(hp_label)

	message_label = _make_label(56, Color(1, 0.9, 0.3))
	message_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message_label.label_settings.outline_size = 8
	message_label.visible = false
	hud.add_child(message_label)

	sub_label = _make_label(22, Color(1, 1, 1, 0.9))
	sub_label.anchor_left = 0.0
	sub_label.anchor_right = 1.0
	sub_label.anchor_top = 0.5
	sub_label.anchor_bottom = 1.0
	sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub_label.visible = false
	hud.add_child(sub_label)

	var hint := _make_label(16, Color(1, 1, 1, 0.75))
	hint.anchor_left = 0.0
	hint.anchor_right = 1.0
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_top = -34.0
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.text = "← → / A D : Move      SPACE : Jump      J : Attack      P : Hitbox View      R : Restart"
	hud.add_child(hint)

	hitbox_debug_label = _make_label(18, Color(1.0, 0.9, 0.25, 0.95))
	hitbox_debug_label.position = Vector2(16, 48)
	hitbox_debug_label.text = "HITBOX VIEW: OFF"
	hitbox_debug_label.visible = false
	hud.add_child(hitbox_debug_label)


func _make_label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	var settings := LabelSettings.new()
	settings.font_size = size
	settings.font_color = color
	settings.outline_size = 4
	settings.outline_color = Color(0.05, 0.05, 0.08, 0.85)
	label.label_settings = settings
	return label


func _make_bar_style(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	return style


func _update_hud() -> void:
	score_label.text = "SCORE %06d" % score
	coin_label.text = "COINS %d/%d" % [coin_count, COINS.size()]
	lives_label.text = "LIVES x%d" % lives
	if player != null:
		_update_player_hp_hud(player.hp, player.MAX_HP)


func _on_player_hp_changed(current_hp: int, maximum_hp: int) -> void:
	_update_player_hp_hud(current_hp, maximum_hp)


func _update_player_hp_hud(current_hp: int, maximum_hp: int) -> void:
	if hp_bar == null or hp_label == null:
		return
	hp_bar.max_value = maximum_hp
	hp_bar.value = current_hp
	hp_label.text = "%d/%d" % [current_hp, maximum_hp]
	var ratio := clampf(float(current_hp) / float(maximum_hp), 0.0, 1.0)
	hp_bar.add_theme_stylebox_override("fill", _make_bar_style(Color(0.9, 0.16, 0.12).lerp(Color(0.2, 0.82, 0.25), ratio), 6))


func _show_message(msg: String, sub: String = "") -> void:
	message_label.text = msg
	message_label.visible = true
	if sub == "":
		sub_label.text = ""
		sub_label.visible = false
	else:
		sub_label.text = sub
		sub_label.visible = true


func _hide_message() -> void:
	message_label.visible = false
	sub_label.visible = false


func _intro() -> void:
	_show_message("READY?", "← → / A D : Move      SPACE : Jump      J : Attack      P : Hitbox View      R : Restart")
	await get_tree().create_timer(2.0).timeout
	if state == GameState.PLAYING:
		_hide_message()


# ------------------------------------------------------------------- BGM

func _setup_bgm() -> void:
	bgm_player = AudioStreamPlayer.new()
	bgm_player.name = "BgmPlayer"
	bgm_player.volume_db = BGM_VOLUME_DB
	add_child(bgm_player)

	# ローカル素材を実行時に読み込む(素材が無い場合はゲーム起動を阻害しないよう警告のみで続行)。
	var bgm: AudioStream = load(BGM_PATH)
	if bgm == null:
		push_warning("BGM not found at '%s'. Continuing without BGM." % BGM_PATH)
		return
	# インポートされたmp3リソースはAudioStreamMP3なので全曲ループを有効にする。
	if bgm is AudioStreamMP3:
		var mp3 := bgm as AudioStreamMP3
		mp3.loop = true
		mp3.loop_offset = 0
	bgm_player.stream = bgm
	bgm_player.play()


func _stop_bgm() -> void:
	if bgm_player == null:
		return
	if bgm_player.playing:
		bgm_player.stop()
	# AudioStreamPlayer に残るストリーム参照を先に解放し、終了時のMP3参照を残さない。
	bgm_player.stream = null


func _notification(what: int) -> void:
	# シーン退出時と破棄時(ゲーム終了)にBGMを停止する。
	# スクリプトの _notification は Node が子ノードを破棄する前に配信されるため、
	# ここで bgm_player はまだ有効なインスタンスである。
	# シーン退出時に停止要求を出すことで、オーディオスレッドが動作中に
	# プレイバックオブジェクトを削除できるようにする。
	if what == NOTIFICATION_EXIT_TREE or what == NOTIFICATION_PREDELETE:
		_stop_bgm()


# ------------------------------------------------------------------- process

func _process(_dt: float) -> void:
	if Input.is_action_just_pressed("restart"):
		get_tree().reload_current_scene()
		return
	if Input.is_action_just_pressed("toggle_hitbox_debug"):
		_set_hitbox_debug_enabled(not hitbox_debug_enabled)
	_update_hitbox_debug_label()
	_update_midground_scroll()
	_update_hit_stop_camera_shake()
	if _test_mode:
		_run_test_step()


func _update_hit_stop_camera_shake() -> void:
	var camera := player.get_node_or_null("Camera2D") as Camera2D if player != null else null
	if camera == null:
		return
	if player.hit_stop_frames > 0:
		_camera_shake_phase += 1
		camera.offset = HIT_STOP_CAMERA_SHAKE_OFFSET if _camera_shake_phase % 2 == 0 else -HIT_STOP_CAMERA_SHAKE_OFFSET
	else:
		_camera_shake_phase = 0
		camera.offset = Vector2.ZERO


func _set_hitbox_debug_enabled(value: bool) -> void:
	hitbox_debug_enabled = value
	if hitbox_debug_label != null:
		hitbox_debug_label.text = "HITBOX VIEW: ON" if value else "HITBOX VIEW: OFF"
		hitbox_debug_label.visible = value
	for node in get_tree().get_nodes_in_group("player"):
		if node.has_method("set_hitbox_debug_enabled"):
			node.set_hitbox_debug_enabled(value)
	for node in get_tree().get_nodes_in_group("enemy"):
		if node.has_method("set_hitbox_debug_enabled"):
			node.set_hitbox_debug_enabled(value)


func _update_hitbox_debug_label() -> void:
	if not hitbox_debug_enabled or hitbox_debug_label == null or player == null:
		return
	var attack_state := "ACTIVE" if player.is_attack_active() else "INACTIVE"
	hitbox_debug_label.text = "HITBOX VIEW: ON    ATTACK: %s" % attack_state


func _update_midground_scroll() -> void:
	if midground_layer == null or player == null:
		return
	var camera := player.get_node_or_null("Camera2D") as Camera2D
	if camera == null:
		return
	var camera_delta := camera.get_screen_center_position() - midground_camera_origin
	# 2D画像をカメラに固定し、3Dカメラを動かして距離ごとの視差を生む。
	midground_layer.position.x = camera_delta.x
	var camera_offset := camera_delta.x * MIDGROUND_3D_CAMERA_SCROLL_RATIO
	midground_camera_3d.position.x = MIDGROUND_3D_CAMERA_POSITION.x + camera_offset
	var camera_target := MIDGROUND_3D_CAMERA_TARGET
	camera_target.x += camera_offset
	midground_camera_3d.look_at(camera_target, Vector3.UP)


func _run_test_step() -> void:
	_test_frame += 1
	match _test_frame:
		5:
			_check(_has_bound_key("move_left") and _has_bound_key("move_right") and _has_bound_key("jump") and _has_bound_key("restart") and _has_bound_key("attack") and _has_bound_key("toggle_hitbox_debug"), "input-map")
			_check(player != null and player.is_in_group("player"), "player-ready")
			_check(_midground_battlefield_ok(), "midground-battlefield")
			_check(_midground_covers_stage_end(), "midground-stage-coverage")
			_check(_midground_reaches_screen_bottom(), "midground-screen-bottom")
			_check(_distant_sky_ok(), "distant-sky")
			_test_camera_origin = (player.get_node("Camera2D") as Camera2D).get_screen_center_position()
			_test_midground_origin = midground_layer.position
			_test_midground_y_origin = midground_layer.position.y
			_test_midground_3d_camera_origin = midground_camera_3d.position
			_test_midground_near_projection = midground_camera_3d.unproject_position(Vector3(73.0, 2.0, -70.0))
			_test_midground_far_projection = midground_camera_3d.unproject_position(Vector3(73.0, 2.0, -130.0))
			_check(_player_walk_sprite_ok(), "player-sprite")
			_check(_player_idle_sprite_ok(), "player-idle-sprite")
			_check(_player_collision_ok(), "player-collision")
			_check(_enemy_collision_ok(), "enemy-collision")
			_check(_enemy_visual_and_attack_ok(), "enemy-pien-motion")
			_check(_hitbox_visualization_nodes_ok(), "hitbox-visualization-nodes")
			_check(_hitbox_toggle_ok(), "hitbox-toggle")
			_check(player.MAX_HP == 100 and player.hp == 100, "player-hp")
			_check(_player_hp_hud_ok(), "player-hp-hud")
			_check(_enemy_hp_ok(), "enemy-hp")
			_check(_damage_system_ok(), "damage-system")
			_check(_attack_system_ok(), "attack-system")
			_check(_attack_input_lock_ok(), "attack-input-lock")
			_check(_enemy_hit_motion_ok(), "enemy-hit-motion")
			_check(_enemy_hit_reaction_cooldown_reset_ok(), "enemy-hit-reaction-cooldown-reset")
			_check(_player_hit_reaction_ok(), "player-hit-reaction")
			_check(_hit_stop_settings_ok(), "hit-stop-settings")
			_check(_hit_stop_motion_ok(), "hit-stop-motion")
			_check(_bgm_stream_ok(), "bgm-ready")
			_check(bgm_player != null and bgm_player.playing, "bgm-playing")
			_attack_overlap_physics_begin()
			_check(get_tree().get_nodes_in_group("coin").size() >= 10, "coins-placed")
			_check(get_tree().get_nodes_in_group("enemy").size() >= 3, "enemies-placed")
			Input.action_press("move_right")
		30:
			Input.action_press("jump")
		34:
			_check(player.velocity.y < -100.0, "jump-velocity")
			_check(player.global_position.x > 120.0, "move-right")
			_check(is_equal_approx(midground_layer.position.y, _test_midground_y_origin), "midground-jump-height")
			_check(is_equal_approx(midground_layer.position.x, _test_midground_origin.x), "midground-before-camera-scroll")
		45:
			Input.action_release("jump")
		80:
			Input.action_release("move_right")
			player.global_position = Vector2(1200.0, SPAWN.y)
			player.velocity = Vector2.ZERO
		100:
			_check(_cliff_probe_ok(), "cliff-probe")
			_check(_stomp_geometry_ok(), "stomp-geometry")
			_check(_hitstop_jump_buffer_ok(), "hitstop-jump-buffer")
			_check(_respawn_input_reset_ok(), "respawn-input-reset")
		120:
			_check(_camera_has_scrolled(), "camera-scroll-started")
			_check(_midground_scroll_is_slower(), "midground-scroll")
			_check(_midground_has_depth_parallax(), "midground-depth-parallax")
			_check(_distant_sky_fixed_to_screen(), "distant-sky-fixed")
		140:
			_check(player.state == player.State.ALIVE, "player-alive")
			if not _test_shutdown_pending:
				_test_shutdown_pending = true
				_finish_test()
		7:
			_check(_attack_overlap_physics_finish(), "attack-overlap-physics")


func _finish_test() -> void:
	_stop_bgm()
	# AudioServer の非同期プレイバック削除が完了する時間を確保してから終了する。
	await get_tree().create_timer(0.2).timeout
	print("TEST SUMMARY: %s" % ("ALL PASS" if _test_ok else "FAILED"))
	get_tree().quit(0 if _test_ok else 1)


# アクションに実キー(keycodeまたはphysical_keycodeがKEY_NONEでない)が
# 少なくとも1つバインドされているか。バインド未定義の形式ミス検出用。
func _has_bound_key(action: String) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key_event := event as InputEventKey
			if key_event.keycode != KEY_NONE or key_event.physical_keycode != KEY_NONE:
				return true
	return false


# BGMストリームが読み込まれており、ループ設定が有効か。
func _bgm_stream_ok() -> bool:
	if bgm_player == null or bgm_player.stream == null:
		return false
	var stream: AudioStream = bgm_player.stream
	if stream is AudioStreamMP3:
		var mp3 := stream as AudioStreamMP3
		return mp3.loop and mp3.loop_offset == 0
	return false


# 3Dフィールド、専用ビューポート、カメラが中景として設定されているか確認する。
func _midground_battlefield_ok() -> bool:
	if midground_layer == null or midground_viewport == null or midground_camera_3d == null:
		return false
	var battlefield := midground_viewport.get_node_or_null("BattlefieldEnvironment0")
	var second_battlefield := midground_viewport.get_node_or_null("BattlefieldEnvironment1")
	var ground := battlefield.get_node_or_null("Ground") as MeshInstance3D if battlefield != null else null
	var city_wall := battlefield.get_node_or_null("CityWall") as MeshInstance3D if battlefield != null else null
	var wall_tail := midground_viewport.get_node_or_null("BattlefieldWallTail/CityWall") as MeshInstance3D
	var display := midground_layer.get_node_or_null("BattlefieldDisplay") as Sprite2D
	return battlefield != null \
		and battlefield.scene_file_path == MIDGROUND_BATTLEFIELD_SCENE.resource_path \
		and ground != null \
		and ground.visible \
		and ground.material_override is ShaderMaterial \
		and is_equal_approx(ground.position.z, -53.0) \
		and is_equal_approx(ground.scale.z, 0.31) \
		and ground.position.z - 250.0 * ground.scale.z >= -132.0 \
		and city_wall != null \
		and city_wall.visible \
		and is_equal_approx(city_wall.scale.y, 0.55) \
		and city_wall.material_override is ShaderMaterial \
		and wall_tail != null \
		and wall_tail.visible \
		and is_equal_approx(wall_tail.scale.y, 0.55) \
		and wall_tail.material_override is ShaderMaterial \
		and second_battlefield != null \
		and display != null \
		and display.texture == midground_viewport.get_texture() \
		and display.material is ShaderMaterial \
		and is_equal_approx(float(midground_viewport.size.x), get_viewport_rect().size.x) \
		and midground_layer.z_index < world.z_index \
		and midground_camera_3d.projection == Camera3D.PROJECTION_PERSPECTIVE \
		and midground_camera_3d.current


# 遠景の空画像が画面全体を覆い、アスペクト比を維持して表示されているか確認する。
func _distant_sky_ok() -> bool:
	if distant_sky == null or distant_sky.texture != DISTANT_SKY_TEXTURE:
		return false
	var viewport_size := get_viewport_rect().size
	var rect_size := distant_sky.size
	return distant_sky.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED \
		and distant_sky.expand_mode == TextureRect.EXPAND_IGNORE_SIZE \
		and is_equal_approx(rect_size.x, viewport_size.x) \
		and is_equal_approx(rect_size.y, viewport_size.y)


# 3D中景の表示範囲が、現在の画面下端まで届いているか確認する。
func _midground_reaches_screen_bottom() -> bool:
	var camera := player.get_node_or_null("Camera2D") as Camera2D
	if camera == null or midground_layer == null:
		return false
	var screen_bottom := camera.get_screen_center_position().y + get_viewport_rect().size.y * 0.5 / camera.zoom.y
	var display := midground_layer.get_node_or_null("BattlefieldDisplay") as Sprite2D
	if display == null or display.texture == null:
		return false
	var display_bottom := midground_layer.global_position.y + display.position.y + display.texture.get_height() * display.scale.y
	return absf(display_bottom - screen_bottom) < 0.1


# 3D中景が、カメラの右端リミットまでパララックス移動しても画面を覆うか確認する。
func _midground_covers_stage_end() -> bool:
	var camera := player.get_node_or_null("Camera2D") as Camera2D
	if camera == null:
		return false
	var screen_width := get_viewport_rect().size.x / camera.zoom.x
	var end_camera_x := float(camera.limit_right) - screen_width * 0.5
	var camera_delta := maxf(0.0, end_camera_x - midground_camera_origin.x)
	var target_distance := MIDGROUND_3D_CAMERA_POSITION.distance_to(MIDGROUND_3D_CAMERA_TARGET)
	var half_view_width := target_distance * tan(deg_to_rad(MIDGROUND_3D_CAMERA_FOV * 0.5)) \
		* float(MIDGROUND_3D_VIEWPORT_SIZE.x) / float(MIDGROUND_3D_VIEWPORT_SIZE.y)
	var camera_end_x := MIDGROUND_3D_CAMERA_TARGET.x + camera_delta * MIDGROUND_3D_CAMERA_SCROLL_RATIO
	var scene_left := MIDGROUND_BATTLEFIELD_START_X - 24.0
	var scene_right := MIDGROUND_BATTLEFIELD_START_X \
		+ float(MIDGROUND_BATTLEFIELD_INSTANCE_COUNT - 1) * MIDGROUND_BATTLEFIELD_SPACING + 80.0
	return camera_end_x - half_view_width >= scene_left and camera_end_x + half_view_width <= scene_right


# カメラが動いたとき、中景の建物群が十分に見え、かつ見かけの移動量が近景より小さいか確認する。
func _midground_scroll_is_slower() -> bool:
	var camera := player.get_node_or_null("Camera2D") as Camera2D
	if camera == null:
		return false
	var camera_delta := camera.get_screen_center_position() - _test_camera_origin
	if absf(camera_delta.x) < 1.0:
		return false
	var midground_delta := midground_layer.position - _test_midground_origin
	var camera3d_delta := midground_camera_3d.position.x - _test_midground_3d_camera_origin.x
	# 表示層は画面固定(カメラと一緒に動く)、3Dカメラは設定比率分だけ動く。
	var structural_ok := absf(midground_delta.x - camera_delta.x) < 0.1 \
		and is_equal_approx(camera3d_delta, camera_delta.x * MIDGROUND_3D_CAMERA_SCROLL_RATIO)
	# 目標深度の建物を見かけで何px動かすか:
	# 3Dカメラ移動量 × 焦点距離(px) × 右軸のx成分 ÷ 注視点までの距離。
	var focal_px := float(MIDGROUND_3D_VIEWPORT_SIZE.y) * 0.5 / tan(deg_to_rad(MIDGROUND_3D_CAMERA_FOV * 0.5))
	var target_distance := MIDGROUND_3D_CAMERA_POSITION.distance_to(MIDGROUND_3D_CAMERA_TARGET)
	var apparent_shift := absf(camera3d_delta) * focal_px \
		* midground_camera_3d.global_transform.basis.x.x / target_distance
	return structural_ok \
		and apparent_shift > absf(camera_delta.x) * MIDGROUND_SCROLL_MIN_FACTOR \
		and apparent_shift < absf(camera_delta.x) * MIDGROUND_SCROLL_FACTOR


# 奥行きの違う点が、3Dカメラ移動に対して異なる量だけ画面上を移動するか確認する。
func _midground_has_depth_parallax() -> bool:
	if midground_camera_3d == null:
		return false
	var near_position := midground_camera_3d.unproject_position(Vector3(73.0, 2.0, -70.0))
	var far_position := midground_camera_3d.unproject_position(Vector3(73.0, 2.0, -130.0))
	var near_shift := absf(near_position.x - _test_midground_near_projection.x)
	var far_shift := absf(far_position.x - _test_midground_far_projection.x)
	return near_shift > far_shift + 0.5


# 遠景がワールドカメラに追従せず、画面上の同じ位置に固定されているか確認する。
func _distant_sky_fixed_to_screen() -> bool:
	if distant_sky == null:
		return false
	return distant_sky.position == Vector2.ZERO \
		and distant_sky.global_position == Vector2.ZERO


# カメラの左端リミットを越えて、実際に画面がスクロールしたか確認する。
func _camera_has_scrolled() -> bool:
	var camera := player.get_node_or_null("Camera2D") as Camera2D
	if camera == null:
		return false
	return absf(camera.get_screen_center_position().x - _test_camera_origin.x) >= 1.0


# プレイヤーに歩行スプライト(AnimatedSprite2D・"walk" が 32 フレームでループ)があるか
# スケールが 1.0(256px 原寸表示)で横縦統一であることを併せて確認する
func _player_walk_sprite_ok() -> bool:
	var sprite := player.get_node_or_null("Visual/WalkSprite")
	if sprite == null or not (sprite is AnimatedSprite2D):
		return false
	if player.walk_motion == null:
		return false
	var frames := (sprite as AnimatedSprite2D).sprite_frames
	if frames == null or not frames.has_animation(player.walk_motion.animation_name):
		return false
	var sp := sprite as AnimatedSprite2D
	var animation_name: StringName = player.walk_motion.animation_name
	var scale_ok: bool = sp.scale == player.walk_motion.sprite_scale
	var offset_ok: bool = sp.offset == player.walk_motion.sprite_offset
	var speed_ok := is_equal_approx(sp.speed_scale, player.walk_motion.fps / 10.0)
	return frames.get_frame_count(animation_name) == player.walk_motion.frame_count() \
		and frames.get_animation_loop(animation_name) == player.walk_motion.loop \
		and scale_ok and offset_ok and speed_ok


# プレイヤーにアイドルスプライト(AnimatedSprite2D・"idle" が 8 フレームでループ)があり、
# 地上で無移動のときに再生・表示されているかを確認する
func _player_idle_sprite_ok() -> bool:
	var sp := player.get_node_or_null("Visual/IdleSprite") as AnimatedSprite2D
	if sp == null or player.idle_motion == null:
		return false
	var frames := sp.sprite_frames
	if frames == null or not frames.has_animation(player.idle_motion.animation_name):
		return false
	var animation_name: StringName = player.idle_motion.animation_name
	var scale_ok: bool = sp.scale == player.idle_motion.sprite_scale
	var offset_ok: bool = sp.offset == player.idle_motion.sprite_offset
	var speed_ok := is_equal_approx(sp.speed_scale, player.idle_motion.fps / 10.0)
	var playing_ok: bool = sp.visible and sp.is_playing() and not player.attacking
	return frames.get_frame_count(animation_name) == player.idle_motion.frame_count() \
		and frames.get_animation_loop(animation_name) == player.idle_motion.loop \
		and scale_ok and offset_ok and speed_ok and playing_ok


# プレイヤーの衝突カプセルが拡大後(半径38.5・高さ241)のものであるか
func _player_collision_ok() -> bool:
	for node in player.find_children("", "CollisionShape2D", true):
		var shape := (node as CollisionShape2D).shape
		if shape is CapsuleShape2D and absf((shape as CapsuleShape2D).radius - 38.5) < 0.1 and absf((shape as CapsuleShape2D).height - 241.0) < 1.0:
			return true
	return false


# 敵の衝突カプセルが 4 倍化後(半径48・高さ112)のものであるか
func _enemy_collision_ok() -> bool:
	for node in get_tree().get_nodes_in_group("enemy"):
		for child in (node as Node2D).find_children("", "CollisionShape2D", true):
			var shape := (child as CollisionShape2D).shape
			if shape is CapsuleShape2D and absf((shape as CapsuleShape2D).radius - 48.0) < 0.1 and absf((shape as CapsuleShape2D).height - 112.0) < 1.0:
				return true
	return false


func _hitbox_visualization_nodes_ok() -> bool:
	if player == null or player.get_node_or_null("HitboxDebug") == null:
		return false
	var enemies := get_tree().get_nodes_in_group("enemy")
	if enemies.is_empty():
		return false
	for enemy in enemies:
		if enemy.get_node_or_null("HitboxDebug") == null:
			return false
	return player.get_node_or_null("CollisionShape2D") is CollisionShape2D \
		and player.get_node_or_null("HurtBox/CollisionShape2D") is CollisionShape2D \
		and player.get_node_or_null("AttackArea/CollisionShape2D") is CollisionShape2D \
		and enemies[0].get_node_or_null("CollisionShape2D") is CollisionShape2D \
		and enemies[0].get_node_or_null("Hurt/CollisionShape2D") is CollisionShape2D


func _hitbox_toggle_ok() -> bool:
	_set_hitbox_debug_enabled(true)
	var enabled_ok: bool = hitbox_debug_enabled and _all_hitbox_debug_nodes_visible()
	_set_hitbox_debug_enabled(false)
	var disabled_ok: bool = not hitbox_debug_enabled and not _all_hitbox_debug_nodes_visible()
	return enabled_ok and disabled_ok


func _all_hitbox_debug_nodes_visible() -> bool:
	var nodes := get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("enemy")
	if nodes.is_empty():
		return false
	for node in nodes:
		var debug_draw := node.get_node_or_null("HitboxDebug") as Node2D
		if debug_draw == null or not debug_draw.visible:
			return false
	return true


func _player_hp_hud_ok() -> bool:
	return hp_bar != null and hp_label != null and hp_bar.max_value == 100.0 and hp_bar.value == 100.0 and hp_label.text == "100/100"


func _enemy_hp_ok() -> bool:
	var enemies := get_tree().get_nodes_in_group("enemy")
	if enemies.is_empty():
		return false
	var enemy := enemies[0]
	return enemy.MAX_HP == 100 and enemy.hp == 100 and enemy.STOMP_AP == 50 and enemy.get_node_or_null("HPBar") is ProgressBar and enemy.get_node_or_null("Hurt") is Area2D


func _enemy_visual_and_attack_ok() -> bool:
	var enemies := get_tree().get_nodes_in_group("enemy")
	if enemies.is_empty():
		return false
	var enemy := enemies[0]
	var normal := enemy.get_node_or_null("Visual/NormalSprite") as Sprite2D
	var attack := enemy.get_node_or_null("Visual/AttackSprite") as Sprite2D
	var panti := enemy.get_node_or_null("Visual/PantiSprite") as Sprite2D
	var death := enemy.get_node_or_null("Visual/DeathSprite") as Sprite2D
	var attack_area := enemy.get_node_or_null("AttackArea") as Area2D
	var hurt_box := player.get_node_or_null("HurtBox") as Area2D
	if normal == null or attack == null or panti == null or death == null or attack_area == null or hurt_box == null:
		return false
	var textures_ok: bool = normal.texture != null and attack.texture != null and panti.texture != null and death.texture != null
	var timing_ok: bool = enemy.attack_motion != null \
		and enemy.attack_motion.prepare_frames == 20 \
		and enemy.attack_motion.grow_frames == 8 \
		and enemy.attack_motion.active_start_frame == 28 \
		and enemy.attack_motion.active_end_frame == 30 \
		and enemy.attack_motion.recovery_end_frame == 36 \
		and enemy.attack_motion.cooldown_frames == 180
	var detection_ok: bool = enemy.DETECTION_DISTANCE == 180.0 and enemy.DETECTION_VERTICAL_DISTANCE == 96.0
	var collision_ok: bool = attack_area.collision_layer == 16 and attack_area.collision_mask == 2 and hurt_box.collision_layer == 2
	var normal_scale_ok: bool = absf(normal.scale.x - 0.375) < 0.001 \
		and (absf(normal.scale.y - 0.4375) < 0.001 or absf(normal.scale.y - 0.385) < 0.001)
	var attack_scale_ok: bool = absf(attack.scale.x - 0.375) < 0.001 and absf(attack.scale.y - 0.4375) < 0.001
	var panti_scale_ok: bool = panti.scale.x >= 0.0 and panti.scale.y >= 0.0
	var original_dir: int = enemy.dir
	enemy.dir = -1
	enemy._update_attack_direction()
	enemy._apply_facing()
	var left_direction_ok: bool = panti.position.x < 0.0 and attack_area.position.x < 0.0
	# 元方向で親指が右寄り。dir=-1(左向き)は元方向=親指右寄り → flip_h=false
	var left_flip_ok: bool = panti.flip_h == false
	enemy.dir = 1
	enemy._update_attack_direction()
	enemy._apply_facing()
	var right_direction_ok: bool = panti.position.x > 0.0 and attack_area.position.x > 0.0
	# dir=1(右向き)は反転=親指左寄り → flip_h=true
	var right_flip_ok: bool = panti.flip_h == true
	enemy.dir = original_dir
	enemy._update_attack_direction()
	enemy._apply_facing()
	var flip_ok: bool = left_flip_ok and right_flip_ok
	var direction_ok: bool = left_direction_ok and right_direction_ok and flip_ok
	var scale_ok: bool = normal_scale_ok and attack_scale_ok and panti_scale_ok
	return textures_ok and timing_ok and detection_ok and collision_ok and scale_ok and direction_ok


func _damage_system_ok() -> bool:
	var enemies := get_tree().get_nodes_in_group("enemy")
	if enemies.is_empty():
		return false
	var enemy := enemies[0]
	var player_hp_before: int = player.hp
	var enemy_position_before: Vector2 = enemy.global_position
	var facing_before: int = enemy.dir
	player.global_position = enemy.global_position + Vector2(150.0, 0.0)
	enemy.dir = -1
	enemy.receive_attack_damage(0, player)
	var facing_player_ok: bool = enemy.dir == 1
	enemy.hit_reaction_frames = 0
	enemy.hit_reaction_airborne = false
	enemy.dir = facing_before
	player.global_position = enemy.global_position + Vector2(0.0, 150.0)
	enemy._on_hurt_body_entered(player)
	var contact_damage_removed: bool = player.hp == player_hp_before
	player.global_position = SPAWN
	enemy.global_position = enemy_position_before
	player.respawn(SPAWN)
	enemy.take_damage(enemy.STOMP_AP)
	var enemy_damage_ok: bool = enemy.hp == 50 and not enemy.dead
	return contact_damage_removed and enemy_damage_ok and facing_player_ok


func _attack_system_ok() -> bool:
	var enemies := get_tree().get_nodes_in_group("enemy")
	if enemies.is_empty():
		return false
	var enemy := enemies[0]
	var attack_area := player.get_node_or_null("AttackArea") as Area2D
	var attack_sprite := player.get_node_or_null("Visual/AttackSprite") as AnimatedSprite2D
	var player_hurt := player.get_node_or_null("HurtBox") as Area2D
	var enemy_hurt := enemy.get_node_or_null("Hurt") as Area2D
	if attack_area == null or attack_sprite == null or player_hurt == null or enemy_hurt == null:
		return false
	var frames_ok: bool = player.attack_motion != null and attack_sprite.sprite_frames != null \
		and attack_sprite.sprite_frames.get_frame_count(player.attack_motion.animation_name) == player.attack_motion.frame_count() \
		and is_equal_approx(attack_sprite.speed_scale, player.attack_motion.fps / 24.0)
	var active_window_ok: bool = player.attack_motion != null \
		and player.attack_motion.active_start_frame == 9 \
		and player.attack_motion.active_end_frame == 12 \
		and player.attack_motion.active_end_frame - player.attack_motion.active_start_frame + 1 == 4
	var collision_ok: bool = attack_area.collision_layer == 8 and attack_area.collision_mask == 4 and enemy_hurt.collision_layer == 4 and enemy_hurt.collision_mask == 10 and player_hurt.collision_mask == 20
	var hp_before: int = enemy.hp
	player.start_attack()
	attack_area.monitoring = true
	enemy._on_hurt_area_entered(attack_area)
	var attack_damage: int = player.attack_motion.damage
	var hit_once: bool = enemy.hp == hp_before - attack_damage
	enemy._on_hurt_area_entered(attack_area)
	var hit_once_only: bool = enemy.hp == hp_before - attack_damage
	player._finish_attack()
	player.hit_stop_frames = 0
	enemy.hp = hp_before
	enemy.hp_changed.emit(enemy.hp, enemy.MAX_HP)
	enemy.hit_reaction_frames = 0
	enemy.hit_reaction_airborne = false
	enemy.hit_stop_frames = 0
	enemy.modulate.a = 1.0
	return frames_ok and active_window_ok and collision_ok and hit_once and hit_once_only


func _attack_input_lock_ok() -> bool:
	var position_before: Vector2 = player.global_position
	player.velocity = Vector2(120.0, 0.0)
	player._jump_buffer = player.JUMP_BUFFER_TIME
	player.start_attack()
	player._physics_process(1.0 / 60.0)
	var movement_locked: bool = is_zero_approx(player.global_position.x - position_before.x) and is_zero_approx(player.velocity.x)
	var jump_locked: bool = player.velocity.y >= 0.0 and is_zero_approx(player._jump_buffer)
	var attack_still_active: bool = player.attacking
	player._finish_attack()
	player.respawn(SPAWN)
	return movement_locked and jump_locked and attack_still_active


func _attack_overlap_physics_begin() -> void:
	var enemies := get_tree().get_nodes_in_group("enemy")
	if enemies.is_empty():
		return
	_attack_overlap_test_enemy = enemies[0] as Node2D
	if _attack_overlap_test_enemy == null or player.get_node_or_null("AttackArea") == null:
		_attack_overlap_test_enemy = null
		return
	var player_position_before: Vector2 = player.global_position
	var attack_motion: MotionData = player.attack_motion
	if attack_motion == null or attack_motion.fps <= 0.0 or attack_motion.frame_count() <= 0:
		_attack_overlap_test_enemy = null
		return
	_attack_overlap_test_hp = _attack_overlap_test_enemy.hp
	player.global_position = Vector2(500.0, 400.0)
	player.facing = 1
	_attack_overlap_test_enemy.global_position = player.global_position + Vector2(attack_motion.hitbox_position.x, 16.0)
	_attack_overlap_test_enemy.hit_reaction_frames = 0
	_attack_overlap_test_enemy_dead_before = _attack_overlap_test_enemy.dead
	_attack_overlap_test_enemy_death_frame_before = _attack_overlap_test_enemy.death_frame
	_attack_overlap_test_enemy.dead = false
	_attack_overlap_test_enemy.attack_frame = -1
	_attack_overlap_test_enemy.attack_cooldown_frame = 9999
	player.start_attack()
	player.attack_area.position = Vector2(attack_motion.hitbox_position.x, attack_motion.hitbox_position.y)
	# 次の物理フレームで有効フレームに入り、更新済みの重なり一覧を検証する。
	player._attack_elapsed = (float(attack_motion.active_start_frame) - 0.1) / attack_motion.fps
	player._update_attack(1.0 / 60.0)
	player.attack_area.monitoring = true
	player.force_update_transform()
	player.attack_area.force_update_transform()
	_attack_overlap_test_enemy.force_update_transform()
	player._handle_attack_area(_attack_overlap_test_enemy.get_node("Hurt"))
	_attack_overlap_test_pending = true
	player.set_meta("attack_overlap_test_player_position", player_position_before)


func _attack_overlap_physics_finish() -> bool:
	if not _attack_overlap_test_pending or _attack_overlap_test_enemy == null:
		return false
	var hit_ok: bool = _attack_overlap_test_enemy.hp == _attack_overlap_test_hp - player.attack_motion.damage
	var player_position_before: Vector2 = player.get_meta("attack_overlap_test_player_position", SPAWN)
	player._finish_attack()
	_attack_overlap_test_enemy.hp = _attack_overlap_test_hp
	_attack_overlap_test_enemy.hp_changed.emit(_attack_overlap_test_enemy.hp, _attack_overlap_test_enemy.MAX_HP)
	_attack_overlap_test_enemy.hit_reaction_frames = 0
	_attack_overlap_test_enemy.hit_reaction_airborne = false
	_attack_overlap_test_enemy.modulate.a = 1.0
	# テスト中の攻撃で入った死亡演出の状態を完全に巻き戻す。
	_attack_overlap_test_enemy.dead = _attack_overlap_test_enemy_dead_before
	_attack_overlap_test_enemy.death_frame = _attack_overlap_test_enemy_death_frame_before
	_attack_overlap_test_enemy.global_position = Vector2(760.0, 544.0)
	player.global_position = player_position_before
	player.respawn(SPAWN)
	if not _attack_overlap_test_enemy.dead:
		# 通常巡回の見た目に戻し、被弾エリアの監視を再有効化する(配置復元後に行う)。
		_attack_overlap_test_enemy._update_normal_visual()
		_attack_overlap_test_enemy.hurt.monitoring = true
	_attack_overlap_test_enemy = null
	_attack_overlap_test_pending = false
	return hit_ok


func _enemy_hit_motion_ok() -> bool:
	var enemies := get_tree().get_nodes_in_group("enemy")
	if enemies.is_empty():
		return false
	var enemy := enemies[0]
	var attacker := player
	var start_position: Vector2 = enemy.global_position
	var start_hp: int = enemy.hp
	attacker.global_position = start_position + Vector2(-120.0, 0.0)
	enemy.receive_attack_damage(attacker.ATTACK_AP, attacker)
	var hp_ok: bool = enemy.hp == start_hp - attacker.ATTACK_AP
	var knockback_ok: bool = enemy.velocity.x > 0.0
	var alpha_ok: bool = is_equal_approx(enemy.modulate.a, enemy.HITSTUN_ALPHA)
	var hit_reaction_ok: bool = enemy.hit_reaction_frames == attacker.attack_motion.hit_reaction_frames
	enemy.hit_stop_frames = 0
	attacker.hit_stop_frames = 0
	enemy._physics_process(0.1)
	var moved_ok: bool = enemy.global_position.x > start_position.x
	var airborne_ok: bool = enemy.global_position.y < start_position.y
	enemy.hit_reaction_frames = 0
	enemy.attack_cooldown_frame = 0
	enemy._physics_process(1.0 / 60.0)
	var airborne_action_locked_ok: bool = enemy.hit_reaction_airborne and enemy.attack_frame < 0
	enemy.modulate.a = 1.0
	enemy.global_position = start_position
	enemy.velocity = Vector2.ZERO
	enemy.hit_reaction_airborne = false
	attacker.global_position = SPAWN
	return hp_ok and knockback_ok and alpha_ok and hit_reaction_ok and moved_ok and airborne_ok and airborne_action_locked_ok


func _player_hit_reaction_ok() -> bool:
	var hp_before: int = player.hp
	player.invincible = 0.0
	player.start_attack()
	player.velocity = Vector2(120.0, 0.0)
	player.take_damage(0, 0, 3, get_tree().get_nodes_in_group("enemy")[0])
	var interrupted_ok: bool = not player.attacking and player.hit_reaction_frames == 3
	var position_before: Vector2 = player.global_position
	player._physics_process(1.0 / 60.0)
	var locked_ok: bool = player.hit_reaction_frames == 2 \
		and not is_zero_approx(player.global_position.x - position_before.x) \
		and player.velocity.y < 0.0
	player.hit_reaction_frames = 0
	player.invincible = 0.0
	player.hp = hp_before
	player.hp_changed.emit(player.hp, player.MAX_HP)
	player.respawn(SPAWN)
	return interrupted_ok and locked_ok


func _enemy_hit_reaction_cooldown_reset_ok() -> bool:
	var enemies := get_tree().get_nodes_in_group("enemy")
	if enemies.is_empty():
		return false
	var enemy := enemies[0]
	var cooldown_before: int = enemy.attack_cooldown_frame
	var reaction_before: int = enemy.hit_reaction_frames
	var attack_frame_before: int = enemy.attack_frame
	enemy.attack_frame = -1
	enemy.hit_reaction_frames = 1
	enemy.attack_cooldown_frame = 99
	enemy.velocity = Vector2(80.0, 0.0)
	enemy._physics_process(1.0 / 60.0)
	var reset_ok: bool = enemy.hit_reaction_frames == 0 and enemy.attack_cooldown_frame == 0
	var knockback_continues_ok: bool = enemy.velocity.x > 0.0
	enemy.hit_reaction_frames = reaction_before
	enemy.hit_reaction_airborne = false
	enemy.attack_cooldown_frame = cooldown_before
	enemy.attack_frame = attack_frame_before
	enemy.velocity = Vector2.ZERO
	enemy.modulate.a = 1.0
	return reset_ok and knockback_continues_ok


func _hit_stop_settings_ok() -> bool:
	var enemies := get_tree().get_nodes_in_group("enemy")
	return not enemies.is_empty() \
		and player.attack_motion != null \
		and player.attack_motion.hit_stop_frames == 8 \
		and enemies[0].attack_motion != null \
		and enemies[0].attack_motion.hit_stop_frames == 8


func _hit_stop_motion_ok() -> bool:
	var enemies := get_tree().get_nodes_in_group("enemy")
	if enemies.is_empty() or player.attack_motion == null:
		return false
	var enemy := enemies[0]
	var player_frame_before: float = player._attack_elapsed
	var enemy_frame_before: int = enemy.attack_frame
	player.apply_hit_stop(player.attack_motion.hit_stop_frames)
	enemy.apply_hit_stop(enemy.attack_motion.hit_stop_frames)
	player._physics_process(1.0 / 60.0)
	enemy._physics_process(1.0 / 60.0)
	_update_hit_stop_camera_shake()
	var player_stopped: bool = player.hit_stop_frames == 7 and is_equal_approx(player._attack_elapsed, player_frame_before)
	var enemy_stopped: bool = enemy.hit_stop_frames == 7 and enemy.attack_frame == enemy_frame_before
	var camera := player.get_node_or_null("Camera2D") as Camera2D
	var camera_shaking: bool = camera != null and camera.offset != Vector2.ZERO
	player.hit_stop_frames = 0
	enemy.hit_stop_frames = 0
	_update_hit_stop_camera_shake()
	var camera_reset: bool = camera != null and camera.offset == Vector2.ZERO
	return player_stopped and enemy_stopped and camera_shaking and camera_reset


# 崖検測レイキャスト: mask=1・exclude=[self] の下で、位置と向きに応じて
# 地面の有無を正しく探ることを確認する(地面セグメント [0,1000]、穴 (1000,1140))。
func _cliff_probe_ok() -> bool:
	var enemies := get_tree().get_nodes_in_group("enemy")
	if enemies.is_empty():
		return false
	var enemy := enemies[0]
	var position_before: Vector2 = enemy.global_position
	var dir_before: int = enemy.dir
	# 地面の途中(探査点 x=542 はセグメント内): 崖でない。
	enemy.global_position = Vector2(500.0, 544.0)
	enemy.dir = 1
	var midground_not_cliff: bool = not enemy._is_cliff_ahead()
	# 穴の縁(探査点 x=1012 は穴 (1000,1140) 内): 崖。
	enemy.global_position = Vector2(970.0, 544.0)
	var edge_is_cliff: bool = enemy._is_cliff_ahead()
	# 穴から反対向き(探査点 x=928 は地面上): 崖でない。
	enemy.dir = -1
	var away_not_cliff: bool = not enemy._is_cliff_ahead()
	enemy.global_position = position_before
	enemy.dir = dir_before
	return midground_not_cliff and edge_is_cliff and away_not_cliff


# 踏みつけ判定: 衝突形状から算出した寸法で、上からなら成立し横なら成立しないことを確認する。
func _stomp_geometry_ok() -> bool:
	var enemies := get_tree().get_nodes_in_group("enemy")
	if enemies.is_empty():
		return false
	var enemy := enemies[0]
	var enemy_position_before: Vector2 = enemy.global_position
	var enemy_hp_before: int = enemy.hp
	var attack_frame_before: int = enemy.attack_frame
	var player_position_before: Vector2 = player.global_position
	var player_velocity_before: Vector2 = player.velocity
	# 敵の真上(頭上から200px・落下中): 踏みつけが成立し、バウンドする。
	enemy.hp = enemy.MAX_HP
	enemy.attack_frame = -1
	player.global_position = enemy.global_position + Vector2(0.0, -200.0)
	player.velocity = Vector2(0.0, 100.0)
	enemy._on_hurt_body_entered(player)
	var stomp_ok: bool = enemy.hp == enemy.MAX_HP - enemy.STOMP_AP \
		and is_equal_approx(player.velocity.y, -360.0)
	# 敵の真横(同じ高さ・150px 離): 踏みつけが成立しない。
	enemy.hp = enemy.MAX_HP
	player.global_position = enemy.global_position + Vector2(150.0, 0.0)
	player.velocity = Vector2(0.0, 100.0)
	enemy._on_hurt_body_entered(player)
	var no_stomp_ok: bool = enemy.hp == enemy.MAX_HP
	# 復元する。
	enemy.hp = enemy_hp_before
	enemy.hp_changed.emit(enemy.hp, enemy.MAX_HP)
	enemy.attack_frame = attack_frame_before
	enemy.global_position = enemy_position_before
	player.global_position = player_position_before
	player.velocity = player_velocity_before
	player._jump_cut = false
	return stomp_ok and no_stomp_ok


# ヒットストップ中のジャンプ入力: 停止中の押下がバッファに記録され、
# 停止終了後の最初のtickでジャンプが成立することを確認する。
func _hitstop_jump_buffer_ok() -> bool:
	var position_before: Vector2 = player.global_position
	var velocity_before: Vector2 = player.velocity
	player.global_position = SPAWN
	player.velocity = Vector2.ZERO
	player.hit_stop_frames = 4
	player._jump_buffer = 0.0
	Input.action_press("jump")
	player._physics_process(1.0 / 60.0)
	player._physics_process(1.0 / 60.0)
	var buffered: bool = player._jump_buffer > 0.0
	player.hit_stop_frames = 0
	player._physics_process(1.0 / 60.0)
	var jumped: bool = player.velocity.y < -100.0
	Input.action_release("jump")
	# 復元する(残留する just_pressed はコヨーテ猶予で止まり、次tick以降は通常状態に戻る)。
	player.velocity = velocity_before
	player.global_position = position_before
	player._jump_buffer = 0.0
	player._coyote = 0.0
	player._jump_cut = false
	player._was_in_air = false
	player._stretch = Vector2.ONE
	return buffered and jumped


# リスポーン時の入力状態リセット: バッファとコヨーテ猶予が破棄されることを確認する。
func _respawn_input_reset_ok() -> bool:
	var position_before: Vector2 = player.global_position
	player._jump_buffer = player.JUMP_BUFFER_TIME
	player._coyote = player.COYOTE_TIME
	player.respawn(SPAWN)
	var cleared: bool = is_zero_approx(player._jump_buffer) and is_zero_approx(player._coyote)
	player.global_position = position_before
	return cleared


func _check(cond: bool, test_name: String) -> void:
	print("TEST [%s] %s" % [test_name, "PASS" if cond else "FAIL"])
	if not cond:
		_test_ok = false

# -------------------------------------------------------------------- signals

func _on_coin_collected() -> void:
	if state != GameState.PLAYING:
		return
	coin_count += 1
	score += 100
	_update_hud()


func _on_enemy_stomped() -> void:
	if state != GameState.PLAYING:
		return
	score += 200
	_update_hud()


func _on_goal_body_entered(body: Node2D) -> void:
	if state != GameState.PLAYING or not body.is_in_group("player"):
		return
	state = GameState.CLEAR
	score += 1000
	Sfx.play("clear")
	_stop_bgm()
	_update_hud()
	player.win()
	_show_message("COURSE CLEAR!", "SCORE %06d      R : Restart" % score)


func _on_player_died() -> void:
	if state != GameState.PLAYING:
		return
	lives -= 1
	_update_hud()
	if lives <= 0:
		state = GameState.GAME_OVER
		Sfx.play("gameover")
		_stop_bgm()
		await get_tree().create_timer(1.4).timeout
		_show_message("GAME OVER", "SCORE %06d      R : Restart" % score)
	else:
		await get_tree().create_timer(1.2).timeout
		if state == GameState.PLAYING:
			player.respawn(SPAWN)
