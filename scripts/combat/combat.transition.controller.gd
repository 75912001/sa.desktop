class_name CombatTransitionController
extends Node

const LOGICAL_WINDOW_SIZE := Vector2i(800, 600)
const TRANSITION_LAYER := 1000
const ENTER_SOUND_ID := 0xd7
const ENTER_SOUND: AudioStream = preload("res://assets/sound/sas_15.wav")

const ENTER_COLUMN_COUNT := 8
const ENTER_ROW_COUNT := 6
const ENTER_TILE_SIZE := Vector2i(100, 100)
const ENTER_FALL_DISTANCE := 700.0
const ENTER_MAX_DELAY_SECONDS := 0.3
const ENTER_MIN_MOVE_SECONDS := 0.45
const ENTER_MAX_MOVE_SECONDS := 0.6
const ENTER_PHASE_SECONDS := ENTER_MAX_DELAY_SECONDS + ENTER_MAX_MOVE_SECONDS

const EXIT_COLUMN_COUNT := 2
const EXIT_ROW_COUNT := 2
const EXIT_TILE_SIZE := Vector2i(400, 300)
const EXIT_MOVE_SECONDS := 0.55
const BLACK_HOLD_SECONDS := 0.15

var transition_layer: CanvasLayer = null
var transition_root: Node2D = null
var black_background: ColorRect = null
var transition_texture: ImageTexture = null
var tile_sprites: Array[Sprite2D] = []
var active_tween: Tween = null
var operation_generation := 0
var transition_active := false
var random_number_generator := RandomNumberGenerator.new()

func _ready() -> void:
    random_number_generator.randomize()
    set_process(false)

# 截取当前主窗口矩形下方的桌面图像. Windows 透明窗口不会稳定出现在该接口返回值中,
# 因此业务前景由 compose_desktop_with_current_viewport() 单独读取并按 alpha 合成.
func capture_desktop_window() -> Image:
    if not DisplayServer.has_feature(DisplayServer.FEATURE_SCREEN_CAPTURE):
        push_warning("当前显示后端不支持屏幕采集, 跳过战斗转场.")
        return null

    var window_size := DisplayServer.window_get_size()
    if window_size.x <= 0 or window_size.y <= 0:
        push_warning("主窗口尺寸无效, 跳过战斗转场: %s" % str(window_size))
        return null

    var window_rect := Rect2i(DisplayServer.window_get_position(), window_size)
    var desktop_image := DisplayServer.screen_get_image_rect(window_rect)
    if desktop_image == null or desktop_image.is_empty() or desktop_image.get_size() != window_size:
        push_warning(
            "桌面采集尺寸异常, 跳过战斗转场: expected=%s actual=%s" % [
                str(window_size),
                str(desktop_image.get_size()) if desktop_image != null else "null",
            ]
        )
        return null
    desktop_image.convert(Image.FORMAT_RGBA8)
    return desktop_image

# 把当前 viewport 的透明业务前景合成到桌面截图, 最终统一为 800x600 逻辑尺寸.
func compose_desktop_with_current_viewport(desktop_image: Image) -> Image:
    if desktop_image == null or desktop_image.is_empty():
        return null

    var foreground_image := get_viewport().get_texture().get_image()
    if foreground_image == null or foreground_image.is_empty():
        push_warning("读取主窗口 viewport 失败, 跳过战斗转场.")
        return null
    if foreground_image.get_size() != desktop_image.get_size():
        push_warning(
            "桌面截图与 viewport 尺寸不一致, 跳过战斗转场: desktop=%s viewport=%s" % [
                str(desktop_image.get_size()),
                str(foreground_image.get_size()),
            ]
        )
        return null

    var composited_image := desktop_image.duplicate() as Image
    foreground_image.convert(Image.FORMAT_RGBA8)
    composited_image.convert(Image.FORMAT_RGBA8)
    composited_image.blend_rect(
        foreground_image,
        Rect2i(Vector2i.ZERO, foreground_image.get_size()),
        Vector2i.ZERO
    )
    if composited_image.get_size() != LOGICAL_WINDOW_SIZE:
        composited_image.resize(
            LOGICAL_WINDOW_SIZE.x,
            LOGICAL_WINDOW_SIZE.y,
            Image.INTERPOLATE_LANCZOS
        )
    return composited_image

func capture_composited_window() -> Image:
    var desktop_image := capture_desktop_window()
    if desktop_image == null:
        return null
    return compose_desktop_with_current_viewport(desktop_image)

# 进入战斗: 8x6 旧画面随机下落, 黑场停留, 再由同一张截图从上方随机拼回.
func play_enter(snapshot: Image) -> bool:
    cancel()
    var generation := operation_generation
    if not _begin_transition(snapshot):
        return false

    _play_enter_sound()
    _build_grid_tiles(ENTER_COLUMN_COUNT, ENTER_ROW_COUNT, ENTER_TILE_SIZE, Vector2.ZERO)
    _animate_enter_tiles_out()
    await get_tree().create_timer(ENTER_PHASE_SECONDS).timeout
    if not _is_operation_current(generation):
        return false

    _clear_tiles()
    await get_tree().create_timer(BLACK_HOLD_SECONDS).timeout
    if not _is_operation_current(generation):
        return false

    _build_grid_tiles(
        ENTER_COLUMN_COUNT,
        ENTER_ROW_COUNT,
        ENTER_TILE_SIZE,
        Vector2(0.0, -ENTER_FALL_DISTANCE)
    )
    _animate_enter_tiles_in()
    await get_tree().create_timer(ENTER_PHASE_SECONDS).timeout
    if not _is_operation_current(generation):
        return false

    _finish_transition()
    return true

# 退出战斗: 2x2 战斗截图向四角散开, 黑场停留, 游戏截图从四角逆向拼回.
func play_exit(combat_snapshot: Image, game_snapshot: Image) -> bool:
    cancel()
    var generation := operation_generation
    if not _begin_transition(combat_snapshot):
        return false

    _build_grid_tiles(EXIT_COLUMN_COUNT, EXIT_ROW_COUNT, EXIT_TILE_SIZE, Vector2.ZERO)
    _animate_exit_tiles_out()
    await get_tree().create_timer(EXIT_MOVE_SECONDS).timeout
    if not _is_operation_current(generation):
        return false

    _clear_tiles()
    await get_tree().create_timer(BLACK_HOLD_SECONDS).timeout
    if not _is_operation_current(generation):
        return false
    if not _replace_transition_texture(game_snapshot):
        cancel()
        return false

    _build_exit_tiles_at_outer_positions()
    _animate_exit_tiles_in()
    await get_tree().create_timer(EXIT_MOVE_SECONDS).timeout
    if not _is_operation_current(generation):
        return false

    _finish_transition()
    return true

func cancel() -> void:
    operation_generation += 1
    _finish_transition()

func is_transition_active() -> bool:
    return transition_active

# 测试可固定随机序列, 正式运行仍在 _ready() 中使用随机种子.
func set_random_seed_for_test(seed: int) -> void:
    random_number_generator.seed = seed

func _process(_delta: float) -> void:
    if not transition_active or transition_root == null or not is_instance_valid(transition_root):
        set_process(false)
        return

    var window_size := DisplayServer.window_get_size()
    transition_root.scale = Vector2(
        float(window_size.x) / float(LOGICAL_WINDOW_SIZE.x),
        float(window_size.y) / float(LOGICAL_WINDOW_SIZE.y)
    )

func _begin_transition(snapshot: Image) -> bool:
    if not _replace_transition_texture(snapshot):
        return false

    transition_layer = CanvasLayer.new()
    transition_layer.name = "CombatTransitionLayer"
    transition_layer.layer = TRANSITION_LAYER
    add_child(transition_layer)

    transition_root = Node2D.new()
    transition_root.name = "TransitionRoot"
    transition_layer.add_child(transition_root)

    black_background = ColorRect.new()
    black_background.name = "BlackBackground"
    black_background.position = Vector2.ZERO
    black_background.size = Vector2(LOGICAL_WINDOW_SIZE)
    black_background.color = Color.BLACK
    black_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    transition_root.add_child(black_background)

    transition_active = true
    set_process(true)
    _process(0.0)
    return true

func _replace_transition_texture(snapshot: Image) -> bool:
    if snapshot == null or snapshot.is_empty() or snapshot.get_size() != LOGICAL_WINDOW_SIZE:
        push_warning(
            "战斗转场截图无效, 直接切换场景: expected=%s actual=%s" % [
                str(LOGICAL_WINDOW_SIZE),
                str(snapshot.get_size()) if snapshot != null else "null",
            ]
        )
        return false
    transition_texture = ImageTexture.create_from_image(snapshot)
    return transition_texture != null

# 原版客户端在普通地图切入战斗状态时立即播放全局音效ID 0xd7,
# 对应data/se/sas_15.wav. 后台战斗不经过本控制器, 因此不会误播转场音效.
func _play_enter_sound() -> void:
    var setting_state := GTrayConfig.get_setting_state()
    var login_state := setting_state["login"] as Dictionary
    if bool(login_state["mute_sound"]):
        return

    assert(ENTER_SOUND != null, "进入战斗音效资源不存在: soundId=%d." % ENTER_SOUND_ID)
    var sound_player := AudioStreamPlayer.new()
    sound_player.name = "EnterCombatSoundPlayer"
    sound_player.stream = ENTER_SOUND
    add_child(sound_player)
    sound_player.finished.connect(sound_player.queue_free, CONNECT_ONE_SHOT)
    sound_player.play()

func _build_grid_tiles(column_count: int, row_count: int, tile_size: Vector2i, start_offset: Vector2) -> void:
    for row_index in range(row_count):
        for column_index in range(column_count):
            var home_position := Vector2(
                float(column_index * tile_size.x),
                float(row_index * tile_size.y)
            )
            var sprite := _create_tile_sprite(
                Rect2i(column_index * tile_size.x, row_index * tile_size.y, tile_size.x, tile_size.y),
                home_position + start_offset,
                home_position
            )
            tile_sprites.append(sprite)

func _build_exit_tiles_at_outer_positions() -> void:
    for row_index in range(EXIT_ROW_COUNT):
        for column_index in range(EXIT_COLUMN_COUNT):
            var home_position := Vector2(
                float(column_index * EXIT_TILE_SIZE.x),
                float(row_index * EXIT_TILE_SIZE.y)
            )
            var outer_offset := _exit_outer_offset(column_index, row_index)
            var sprite := _create_tile_sprite(
                Rect2i(
                    column_index * EXIT_TILE_SIZE.x,
                    row_index * EXIT_TILE_SIZE.y,
                    EXIT_TILE_SIZE.x,
                    EXIT_TILE_SIZE.y
                ),
                home_position + outer_offset,
                home_position
            )
            tile_sprites.append(sprite)

func _create_tile_sprite(region_rect: Rect2i, start_position: Vector2, home_position: Vector2) -> Sprite2D:
    var sprite := Sprite2D.new()
    sprite.texture = transition_texture
    sprite.region_enabled = true
    sprite.region_rect = Rect2(region_rect)
    sprite.centered = false
    sprite.position = start_position
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    sprite.set_meta("home_position", home_position)
    transition_root.add_child(sprite)
    return sprite

func _animate_enter_tiles_out() -> void:
    active_tween = create_tween().set_parallel(true)
    for sprite in tile_sprites:
        var delay_seconds := random_number_generator.randf_range(0.0, ENTER_MAX_DELAY_SECONDS)
        var move_seconds := random_number_generator.randf_range(ENTER_MIN_MOVE_SECONDS, ENTER_MAX_MOVE_SECONDS)
        active_tween.tween_property(
            sprite,
            "position:y",
            sprite.position.y + ENTER_FALL_DISTANCE,
            move_seconds
        ).set_delay(delay_seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)

func _animate_enter_tiles_in() -> void:
    active_tween = create_tween().set_parallel(true)
    for sprite in tile_sprites:
        var home_position: Vector2 = sprite.get_meta("home_position")
        var delay_seconds := random_number_generator.randf_range(0.0, ENTER_MAX_DELAY_SECONDS)
        var move_seconds := random_number_generator.randf_range(ENTER_MIN_MOVE_SECONDS, ENTER_MAX_MOVE_SECONDS)
        active_tween.tween_property(
            sprite,
            "position:y",
            home_position.y,
            move_seconds
        ).set_delay(delay_seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _animate_exit_tiles_out() -> void:
    active_tween = create_tween().set_parallel(true)
    for tile_index in range(tile_sprites.size()):
        var column_index := tile_index % EXIT_COLUMN_COUNT
        var row_index := tile_index / EXIT_COLUMN_COUNT
        var sprite := tile_sprites[tile_index]
        var target_position := sprite.position + _exit_outer_offset(column_index, row_index)
        active_tween.tween_property(sprite, "position", target_position, EXIT_MOVE_SECONDS).set_trans(
            Tween.TRANS_CUBIC
        ).set_ease(Tween.EASE_IN)

func _animate_exit_tiles_in() -> void:
    active_tween = create_tween().set_parallel(true)
    for sprite in tile_sprites:
        var home_position: Vector2 = sprite.get_meta("home_position")
        active_tween.tween_property(sprite, "position", home_position, EXIT_MOVE_SECONDS).set_trans(
            Tween.TRANS_CUBIC
        ).set_ease(Tween.EASE_OUT)

func _exit_outer_offset(column_index: int, row_index: int) -> Vector2:
    return Vector2(
        -float(EXIT_TILE_SIZE.x) if column_index == 0 else float(EXIT_TILE_SIZE.x),
        -float(EXIT_TILE_SIZE.y) if row_index == 0 else float(EXIT_TILE_SIZE.y)
    )

func _clear_tiles() -> void:
    if active_tween != null and active_tween.is_valid():
        active_tween.kill()
    active_tween = null
    for sprite in tile_sprites:
        if sprite != null and is_instance_valid(sprite):
            sprite.visible = false
            sprite.queue_free()
    tile_sprites.clear()

func _finish_transition() -> void:
    transition_active = false
    set_process(false)
    _clear_tiles()
    transition_texture = null
    black_background = null
    transition_root = null
    if transition_layer != null and is_instance_valid(transition_layer):
        transition_layer.queue_free()
    transition_layer = null

func _is_operation_current(generation: int) -> bool:
    return transition_active and generation == operation_generation and is_inside_tree()
