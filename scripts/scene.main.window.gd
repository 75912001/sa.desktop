class_name MainWindow
extends Node2D

# MainWindow 是 scenes/main.window.tscn 的根节点脚本, 管理主窗口业务状态和按角色缓存的场景.
# 它负责主透明无边框窗口外壳、调试边框、空白区域拖拽、ContentRoot 页面挂载,
# CharacterWindowManager 负责把同一批场景在主窗口与独立角色窗口之间迁移,
# 运行时 WindowController helper 的生命周期, 把真实主窗口实例注册到 GMainWindow,
# 再触发 GTray 初始化托盘流程.
# 页面切换只替换 ContentRoot 的子节点, 不调用 change_scene_to_file(),
# 因此 Autoload、系统托盘和真实 OS 窗口不会被业务页面释放影响.

const FLOATING_MESSAGE_ERROR_COLOR := Color(1.0, 0.25, 0.25, 1.0)
const FLOATING_MESSAGE_ITEM_ACQUIRED_COLOR := Color("#FFD84A")
const BATTLE_END_MUSIC_INDEX := 0
const BATTLE_BGM_INDEX := 5
const BATTLE_END_MUSIC := preload("res://assets/audio/bgm/sabgm_s0.wav")
const BATTLE_BGM := preload("res://assets/audio/bgm/sabgm_b0.wav")
const OriginalAudioCatalog := preload("res://scripts/audio/original.audio.catalog.gd")
const FloatingMessagePresenterScript := preload("res://scripts/window/character.floating.message.presenter.gd")

# 当前显示中的业务页面实例.
# game 和 combat 场景都按角色槽位缓存; current_scene 只指向当前标签可见的页面,
# 后台角色的战斗通知直接路由到缓存实例, 不会抢占当前角色标签.
var current_scene: Node = null
var current_scene_path := ""

# 已上线角色对应的 game/combat 场景缓存.
# 两个字典都以角色槽位下标为 key; 角色下线只释放该槽位的全部页面.
var game_scenes_by_slot: Dictionary = {}
var combat_scenes_by_slot: Dictionary = {}
var active_character_slot_index := -1

# ContentRoot 是 main.window.tscn 里的业务页面挂载点.
# @onready 会等 MainWindow 和子节点都进入场景树后再取节点, 避免脚本加载阶段访问不存在的子节点.
@onready var content_root: Node2D = get_node_or_null("ContentRoot") as Node2D

var floating_message_layer: CanvasLayer = null
var floating_message_label: Label = null
var floating_message_tween: Tween = null
var queued_floating_message := ""
var queued_floating_message_color := Color.WHITE
var has_queued_floating_message := false

# 主窗口和独立角色窗口各自持有转场控制器. 状态按槽位隔离,
# 用 generation 让同一槽位被取消后的旧异步回调自然失效.
var combat_transition_controller: CombatTransitionController = null
var combat_transition_generation_by_slot: Dictionary = {}
var combat_transition_state_by_slot: Dictionary = {}

# 每个角色槽位持有自己的音乐播放器; 已开启声音的多个角色可以同时播放.
# 播放器挂在 MainWindow 下, 使战斗结束音乐不会随 CombatScene 退场而被提前释放.
var music_player_by_slot: Dictionary = {}
var music_kind_by_slot: Dictionary = {}
var map_music_index_by_slot: Dictionary = {}
var battle_music_index_by_slot: Dictionary = {}
var next_battle_music_index_by_slot: Dictionary = {}

# MainWindow 内部创建并持有的窗口行为控制器.
# WindowController 不作为 Autoload 暴露, 由 MainWindow 统一封装拖拽、缩放、透明度、鼠标穿透和窗口显隐行为.
# 它是运行时 helper 节点, 会挂到 MainWindow 生命周期下, 所以 Godot IDE 的静态场景树里不会显示它.
var window_controller: WindowController = null
var character_window_manager: CharacterWindowManager = null

# `_ready()` 是 Godot 的生命周期函数.
# 当 MainWindow 节点和它的子节点都已经创建完成、可以安全访问 `$子节点` 时, Godot 会自动调用它.
# 这里的启动顺序很重要:
# 1. 校验 ContentRoot, 防止主场景结构变化后继续执行外部窗口副作用.
# 2. 创建窗口控制器并配置主窗口, 保证透明、无边框和尺寸正确.
# 3. 注册 GMainWindow.main_window, GTray 再从全局入口读取主窗口和窗口控制器.
# 4. 不直接加载业务页. 未启用自动登入时 ContentRoot 保持为空, 账号登录从托盘选项窗口进入.
func _ready() -> void:
    assert(content_root != null, "MainWindow 缺少 ContentRoot, 无法初始化主窗口.")
    GMainWindow.main_window = self
    _ensure_window_controller()
    _ensure_character_window_manager()
    _configure_window()
    _ensure_combat_transition_controller()
    GTray.initialize()
    if not GTrayConfig.character_sound_enabled_changed.is_connected(_on_character_sound_enabled_changed):
        GTrayConfig.character_sound_enabled_changed.connect(_on_character_sound_enabled_changed)

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_WINDOW_FOCUS_IN and character_window_manager != null:
        character_window_manager.activate_main_window_slot()

# 在主窗口上方显示短暂飘字. 调用方可传入语义颜色, 未传入时保持红色错误提示; 新消息会替换旧消息并重启动画.
func show_floating_message(message: String, color: Color = FLOATING_MESSAGE_ERROR_COLOR) -> void:
    if _has_active_combat_transition():
        queued_floating_message = message
        queued_floating_message_color = color
        has_queued_floating_message = true
        return
    _show_floating_message_now(message, color)

func show_floating_message_for_slot(slot_index: int, message: String, color: Color = FLOATING_MESSAGE_ERROR_COLOR) -> void:
    if (
        character_window_manager != null
        and character_window_manager.show_floating_message_for_slot(slot_index, message, color)
    ):
        return
    show_floating_message(message, color)

func _show_floating_message_now(message: String, color: Color) -> void:
    if floating_message_layer == null or not is_instance_valid(floating_message_layer):
        var presenter = FloatingMessagePresenterScript.new()
        presenter.name = "FloatingMessagePresenter"
        add_child(presenter)
        floating_message_layer = presenter

    var presenter = floating_message_layer
    assert(presenter != null, "主窗口提示层类型错误.")
    presenter.show_message(message, color)
    floating_message_label = presenter.message_label
    floating_message_tween = presenter.message_tween

# 清空所有业务页面.
# 重新登录或需要完全重置 ContentRoot 时调用; 普通角色下线只释放对应槽位的 game 场景.
func clear_scene() -> void:
    _cancel_active_combat_transition()
    _stop_all_character_music()
    _free_current_transient_scene()
    for slot_key in game_scenes_by_slot.keys():
        _free_scene(game_scenes_by_slot[slot_key])
    for slot_key in combat_scenes_by_slot.keys():
        _free_scene(combat_scenes_by_slot[slot_key])
    game_scenes_by_slot.clear()
    combat_scenes_by_slot.clear()
    battle_music_index_by_slot.clear()
    next_battle_music_index_by_slot.clear()

    current_scene = null
    current_scene_path = ""
    active_character_slot_index = -1
    if character_window_manager != null:
        character_window_manager.refresh()

# 切换窗口中的业务内容.
# 这里先加载新场景, 加载成功后再释放旧页面; 如果路径错误, 当前页面会保留, 方便暴露错误且避免黑屏.
# 新页面只作为 ContentRoot 子节点加入当前窗口, 不调用子场景的可选 initialize() 约定.
# 需要页面初始化参数时, 优先设计明确的页面脚本 API, 不在 MainWindow 里用动态方法名隐式分发.
func switch_scene(scene_path: String) -> void:
    var packed_scene: PackedScene = load(scene_path) as PackedScene
    assert(packed_scene != null, "无法加载场景: %s" % scene_path)

    clear_scene()

    current_scene = packed_scene.instantiate()
    current_scene_path = scene_path
    content_root.add_child(current_scene)
    _set_passive_controls_to_pass(current_scene)

# 为指定角色槽位创建或返回已缓存的 game 场景.
# 只有服务端确认角色上线后才会调用这里, 因此 character_record 必须是有效的非空槽位记录.
func ensure_game_scene_for_slot(slot_index: int, character_record) -> Node:
    assert(slot_index >= 0, "角色槽位下标非法: %d" % slot_index)
    assert(character_record != null and character_record.get_base() != null and int(character_record.get_base().get_uuid()) != 0, "缺少有效角色记录, 无法创建 game 场景.")

    var cached_scene := _valid_game_scene(slot_index)
    if cached_scene != null:
        return cached_scene

    var packed_scene: PackedScene = load(Constants.GAME_SCENE) as PackedScene
    assert(packed_scene != null, "无法加载游戏场景: %s" % Constants.GAME_SCENE)

    var game_scene := packed_scene.instantiate()
    assert(game_scene.has_method("initialize"), "游戏场景缺少 initialize(slot_index, character_record) 入口.")
    game_scene.call("initialize", slot_index, character_record)
    _set_scene_visible(game_scene, false)
    game_scenes_by_slot[slot_index] = game_scene
    content_root.add_child(game_scene)
    _set_passive_controls_to_pass(game_scene)
    if character_window_manager != null:
        character_window_manager.scene_created(slot_index)
    return game_scene

func game_scene_for_slot(slot_index: int) -> Node:
    return _valid_game_scene(slot_index)

# 激活指定角色槽位当前应显示的场景.
# 该角色战斗中优先显示 combat, 否则显示 game; 标签切换不会影响其他角色的后台运行态.
func activate_game_scene_for_slot(slot_index: int) -> void:
    if character_window_manager != null:
        active_character_slot_index = slot_index
        character_window_manager.activate_slot(slot_index)
        _sync_visible_combat_music()
        return

    if _has_active_combat_transition():
        if _has_active_combat_transition(slot_index):
            active_character_slot_index = slot_index
            return
        _cancel_active_combat_transition()

    active_character_slot_index = slot_index
    _hide_all_character_scenes()

    if slot_index < 0:
        current_scene = null
        current_scene_path = ""
        _sync_visible_combat_music()
        return

    var combat_scene := _valid_combat_scene(slot_index)
    if combat_scene != null:
        _set_scene_visible(combat_scene, true)
        current_scene = combat_scene
        current_scene_path = Constants.COMBAT_SCENE
        _sync_visible_combat_music()
        return

    var game_scene := _valid_game_scene(slot_index)
    if game_scene == null:
        current_scene = null
        current_scene_path = ""
        _sync_visible_combat_music()
        return

    _set_scene_visible(game_scene, true)
    current_scene = game_scene
    current_scene_path = Constants.GAME_SCENE
    _sync_visible_combat_music()

# 角色下线后释放该槽位的 game 和 combat 场景.
# 若释放的是当前激活槽位, 主窗口内容立即清空; 其他在线槽位的缓存不受影响.
func remove_character_scenes_for_slot(slot_index: int) -> void:
    if _has_active_combat_transition(slot_index):
        _cancel_active_combat_transition(slot_index)

    var game_scene := _valid_game_scene(slot_index)
    if game_scene != null:
        _free_scene(game_scene)
    game_scenes_by_slot.erase(slot_index)

    var combat_scene := _valid_combat_scene(slot_index)
    if combat_scene != null:
        _free_scene(combat_scene)
    combat_scenes_by_slot.erase(slot_index)
    _stop_character_music(slot_index)
    map_music_index_by_slot.erase(slot_index)
    battle_music_index_by_slot.erase(slot_index)
    next_battle_music_index_by_slot.erase(slot_index)
    if character_window_manager != null:
        character_window_manager.scene_removed(slot_index)


    if active_character_slot_index == slot_index:
        var next_slot_index := -1
        if character_window_manager != null:
            next_slot_index = character_window_manager.main_slot_index
        activate_game_scene_for_slot(next_slot_index)

func get_active_character_slot_index() -> int:
    return active_character_slot_index

# 每个已开启声音的角色在自己的战斗结算中切换结束音乐, 不受窗口焦点影响.
func play_combat_end_music_for_slot(slot_index: int) -> void:
    if _valid_combat_scene(slot_index) == null:
        return
    _play_character_music(BATTLE_END_MUSIC, slot_index, "end")

# 捕获成功临时播放索引0, 随后恢复该场战斗的BGM. 校验场景身份, 避免旧协程影响新战斗.
func set_capture_music_for_slot(slot_index: int, source_scene: CombatScene, active: bool) -> void:
    assert(slot_index >= 0, "捕获音乐角色槽位下标无效: %d." % slot_index)
    if source_scene == null or _valid_combat_scene(slot_index) != source_scene:
        return
    if active:
        _play_character_music(BATTLE_END_MUSIC, slot_index, "capture")
    else:
        _play_battle_music_for_slot(slot_index)

func _on_capture_failure_reported(message: String, slot_index: int, source_scene: CombatScene) -> void:
    if _valid_combat_scene(slot_index) == source_scene:
        show_floating_message_for_slot(slot_index, message)

func update_map_music_for_slot(slot_index: int, bgm_index: int) -> void:
    assert(slot_index >= 0 and OriginalAudioCatalog.has_bgm_index(bgm_index), "地图 BGM 索引非法: slot=%d index=%d." % [slot_index, bgm_index])
    map_music_index_by_slot[slot_index] = bgm_index
    if _valid_combat_scene(slot_index) == null:
        _play_character_music(OriginalAudioCatalog.bgm_stream(bgm_index), slot_index, "map:%d" % bgm_index)

func set_next_battle_music_for_slot(slot_index: int, bgm_index: int) -> void:
    assert(slot_index >= 0 and OriginalAudioCatalog.has_bgm_index(bgm_index), "战斗 BGM 索引非法: slot=%d index=%d." % [slot_index, bgm_index])
    next_battle_music_index_by_slot[slot_index] = bgm_index

func has_next_battle_music_for_slot(slot_index: int) -> bool:
    return next_battle_music_index_by_slot.has(slot_index)

func clear_next_battle_music_for_slot(slot_index: int) -> void:
    next_battle_music_index_by_slot.erase(slot_index)

func _prepare_battle_music_for_slot(slot_index: int) -> void:
    battle_music_index_by_slot[slot_index] = int(next_battle_music_index_by_slot.get(slot_index, BATTLE_BGM_INDEX))
    next_battle_music_index_by_slot.erase(slot_index)

func _play_battle_music_for_slot(slot_index: int) -> void:
    var bgm_index := int(battle_music_index_by_slot.get(slot_index, BATTLE_BGM_INDEX))
    _play_character_music(OriginalAudioCatalog.bgm_stream(bgm_index), slot_index, "battle:%d" % bgm_index)

# 指定角色全局结算或本角色离场后恢复该槽位的game场景并释放combat场景.
# 每个可见的独立角色窗口播放自己的退出转场.
# 游戏场景恢复后只发送一次CombatFlowCompleteReq.
func return_to_game_scene_for_slot(slot_index: int, character_uuid: int) -> void:
    var combat_scene := _valid_combat_scene(slot_index)
    if combat_scene == null:
        return

    var game_scene := _valid_game_scene(slot_index)
    assert(game_scene != null, "战斗退出后缺少角色 %d 的非战斗场景." % character_uuid)
    var transition_controller := _transition_controller_for_slot(slot_index)
    var independently_visible := character_window_manager != null
    var should_play_transition := (
        (independently_visible or active_character_slot_index == slot_index)
        and not _has_active_combat_transition(slot_index)
        and (independently_visible or current_scene == combat_scene)
        and transition_controller != null
    )
    if not should_play_transition:
        _complete_return_to_game_scene(slot_index, character_uuid)
        return

    var desktop_image := transition_controller.capture_desktop_window()
    var combat_snapshot := transition_controller.compose_desktop_with_current_viewport(desktop_image)

    _set_scene_visible(combat_scene, false)
    _set_scene_visible(game_scene, true)
    if active_character_slot_index == slot_index:
        current_scene = game_scene
        current_scene_path = Constants.GAME_SCENE
    RenderingServer.force_draw(false)

    var game_snapshot := transition_controller.compose_desktop_with_current_viewport(desktop_image)
    if combat_snapshot == null or game_snapshot == null:
        _complete_return_to_game_scene(slot_index, character_uuid)
        return

    var generation := _begin_combat_transition("exit", slot_index, character_uuid, transition_controller)
    _run_exit_combat_transition(generation, slot_index, character_uuid, combat_snapshot, game_snapshot, transition_controller)

# 为指定角色槽位创建战斗场景并注入开战快照.
# 每个可见的独立角色窗口播放自己的进入转场.
func ensure_combat_scene_for_slot(slot_index: int, character_uuid: int, battle_start) -> Node:
    assert(slot_index >= 0, "角色槽位下标非法: %d" % slot_index)
    assert(character_uuid > 0, "战斗角色 UUID 无效: %d" % character_uuid)
    assert(battle_start != null, "开战快照不能为空.")
    _prepare_battle_music_for_slot(slot_index)

    var packed_scene: PackedScene = load(Constants.COMBAT_SCENE) as PackedScene
    assert(packed_scene != null, "无法加载战斗场景: %s" % Constants.COMBAT_SCENE)

    if _has_active_combat_transition(slot_index):
        _cancel_active_combat_transition(slot_index)

    var transition_controller := _transition_controller_for_slot(slot_index)
    var independently_visible := character_window_manager != null
    var should_play_transition := (
        (independently_visible or active_character_slot_index == slot_index)
        and (independently_visible or current_scene_path == Constants.GAME_SCENE)
        and (independently_visible or current_scene == _valid_game_scene(slot_index))
        and transition_controller != null
    )
    var entry_snapshot: Image = null
    if should_play_transition:
        entry_snapshot = transition_controller.capture_composited_window()

    var previous_scene := _valid_combat_scene(slot_index)
    if previous_scene != null:
        _free_scene(previous_scene)

    var combat_scene := packed_scene.instantiate() as CombatScene
    assert(combat_scene != null, "战斗场景根节点必须使用 CombatScene 脚本.")
    combat_scene.capture_failure_reported.connect(_on_capture_failure_reported.bind(slot_index, combat_scene))
    _set_scene_visible(combat_scene, false)
    combat_scenes_by_slot[slot_index] = combat_scene
    content_root.add_child(combat_scene)
    _set_passive_controls_to_pass(combat_scene)

    combat_scene.prepare_combat(slot_index, character_uuid, battle_start)
    if character_window_manager != null:
        character_window_manager.scene_created(slot_index)
    if should_play_transition and entry_snapshot != null:
        _hide_character_scenes_for_slot(slot_index)
        _set_scene_visible(combat_scene, true)
        if active_character_slot_index == slot_index:
            current_scene = combat_scene
            current_scene_path = Constants.COMBAT_SCENE
        var generation := _begin_combat_transition("enter", slot_index, character_uuid, transition_controller)
        _run_enter_combat_transition(generation, slot_index, combat_scene, entry_snapshot, transition_controller)
        return combat_scene

    combat_scene.activate_prepared_combat_without_entrance()
    _play_battle_music_for_slot(slot_index)
    if active_character_slot_index == slot_index:
        activate_game_scene_for_slot(slot_index)
    return combat_scene

func combat_scene_for_slot(slot_index: int) -> Node:
    return _valid_combat_scene(slot_index)

func _run_enter_combat_transition(
    generation: int,
    slot_index: int,
    combat_scene: CombatScene,
    entry_snapshot: Image,
    transition_controller: CombatTransitionController
) -> void:
    var transition_completed: bool = await transition_controller.play_enter(
        entry_snapshot,
        GTrayConfig.get_character_sound_enabled(character_uuid_for_slot(slot_index))
    )
    if not _is_combat_transition_current(generation, "enter", slot_index):
        return
    if (
        not transition_completed
        or _valid_combat_scene(slot_index) != combat_scene
    ):
        if is_instance_valid(combat_scene):
            combat_scene.activate_prepared_combat_without_entrance()
        if _valid_combat_scene(slot_index) == combat_scene:
            _play_battle_music_for_slot(slot_index)
        _finish_combat_transition(generation, slot_index)
        return

    _play_battle_music_for_slot(slot_index)
    var entrance_completed: bool = await combat_scene.play_camp_entrance()
    if not _is_combat_transition_current(generation, "enter", slot_index):
        return
    if entrance_completed:
        combat_scene.activate_prepared_combat()
    else:
        combat_scene.activate_prepared_combat_without_entrance()
    _finish_combat_transition(generation, slot_index)

func _run_exit_combat_transition(
    generation: int,
    slot_index: int,
    character_uuid: int,
    combat_snapshot: Image,
    game_snapshot: Image,
    transition_controller: CombatTransitionController
) -> void:
    await transition_controller.play_exit(combat_snapshot, game_snapshot)
    if not _is_combat_transition_current(generation, "exit", slot_index):
        return
    _complete_return_to_game_scene(slot_index, character_uuid)
    _finish_combat_transition(generation, slot_index)

func _begin_combat_transition(
    kind: String,
    slot_index: int,
    character_uuid: int,
    transition_controller: CombatTransitionController
) -> int:
    var generation := int(combat_transition_generation_by_slot.get(slot_index, 0)) + 1
    combat_transition_generation_by_slot[slot_index] = generation
    combat_transition_state_by_slot[slot_index] = {
        "kind": kind,
        "character_uuid": character_uuid,
        "controller": transition_controller,
    }
    return generation

func _finish_combat_transition(generation: int, slot_index: int) -> void:
    if not _is_combat_transition_current(generation, "", slot_index):
        return
    combat_transition_state_by_slot.erase(slot_index)
    if combat_transition_state_by_slot.is_empty():
        _flush_queued_floating_message()

func _cancel_active_combat_transition(slot_index: int = -1) -> void:
    if slot_index < 0:
        for slot_key in combat_transition_state_by_slot.keys():
            _cancel_active_combat_transition(int(slot_key))
        return
    if not _has_active_combat_transition(slot_index):
        return

    var state := combat_transition_state_by_slot[slot_index] as Dictionary
    var transition_kind := str(state["kind"])
    var character_uuid := int(state["character_uuid"])
    combat_transition_generation_by_slot[slot_index] = int(combat_transition_generation_by_slot.get(slot_index, 0)) + 1
    combat_transition_state_by_slot.erase(slot_index)
    var transition_controller := state["controller"] as CombatTransitionController
    if transition_controller != null and is_instance_valid(transition_controller):
        transition_controller.cancel()

    var combat_scene := _valid_combat_scene(slot_index) as CombatScene
    if transition_kind == "enter" and combat_scene != null:
        combat_scene.activate_prepared_combat_without_entrance()
    elif transition_kind == "exit":
        _complete_return_to_game_scene(slot_index, character_uuid)
    if combat_transition_state_by_slot.is_empty():
        _flush_queued_floating_message()

func _complete_return_to_game_scene(slot_index: int, character_uuid: int) -> void:
    var combat_scene := _valid_combat_scene(slot_index)
    if combat_scene == null:
        return

    _free_scene(combat_scene)
    combat_scenes_by_slot.erase(slot_index)
    battle_music_index_by_slot.erase(slot_index)
    next_battle_music_index_by_slot.erase(slot_index)
    var game_scene := _valid_game_scene(slot_index)
    assert(game_scene != null, "战斗结束后缺少角色 %d 的非战斗场景." % character_uuid)
    _hide_character_scenes_for_slot(slot_index)
    if character_window_manager != null:
        character_window_manager.scene_removed(slot_index)
    var independently_visible := character_window_manager != null
    if independently_visible or active_character_slot_index == slot_index:
        _set_scene_visible(game_scene, true)
    if active_character_slot_index == slot_index:
        current_scene = game_scene
        current_scene_path = Constants.GAME_SCENE
    _play_map_music_for_slot(slot_index)
    GTray.send_combat_flow_complete(character_uuid)

func _is_combat_transition_current(generation: int, kind: String, slot_index: int) -> bool:
    if generation != int(combat_transition_generation_by_slot.get(slot_index, 0)):
        return false
    if not combat_transition_state_by_slot.has(slot_index):
        return false
    if kind.is_empty():
        return true
    var state := combat_transition_state_by_slot[slot_index] as Dictionary
    return str(state["kind"]) == kind

func _has_active_combat_transition(slot_index: int = -1) -> bool:
    if slot_index < 0:
        return not combat_transition_state_by_slot.is_empty()
    return combat_transition_state_by_slot.has(slot_index)

func _sync_visible_combat_music() -> void:
    if active_character_slot_index >= 0:
        _sync_character_music(active_character_slot_index)

func _sync_character_music(slot_index: int) -> void:
    var character_uuid := character_uuid_for_slot(slot_index)
    if character_uuid <= 0 or not GTrayConfig.get_character_sound_enabled(character_uuid):
        _stop_character_music(slot_index)
        return
    var combat_scene := _valid_combat_scene(slot_index) as CombatScene
    if combat_scene != null:
        if combat_scene.capture_success_music_active:
            _play_character_music(BATTLE_END_MUSIC, slot_index, "capture")
        elif combat_scene.battle_settlement != null:
            _play_character_music(BATTLE_END_MUSIC, slot_index, "end")
        else:
            _play_battle_music_for_slot(slot_index)
        return
    _play_map_music_for_slot(slot_index)

func _play_map_music_for_slot(slot_index: int) -> void:
    if not map_music_index_by_slot.has(slot_index):
        _stop_character_music(slot_index)
        return
    var bgm_index := int(map_music_index_by_slot[slot_index])
    _play_character_music(OriginalAudioCatalog.bgm_stream(bgm_index), slot_index, "map:%d" % bgm_index)

func _play_character_music(stream: AudioStream, slot_index: int, music_kind: String) -> void:
    var character_uuid := character_uuid_for_slot(slot_index)
    if character_uuid <= 0 or not GTrayConfig.get_character_sound_enabled(character_uuid):
        _stop_character_music(slot_index)
        return
    assert(stream != null, "角色音乐资源不存在: kind=%s slot=%d." % [music_kind, slot_index])
    var player := _ensure_character_music_player(slot_index)
    if player.playing and player.stream == stream and str(music_kind_by_slot.get(slot_index, "")) == music_kind:
        return
    player.stop()
    player.stream = stream
    music_kind_by_slot[slot_index] = music_kind
    player.play()

func _stop_character_music(slot_index: int) -> void:
    var player = music_player_by_slot.get(slot_index) as AudioStreamPlayer
    if player != null and is_instance_valid(player):
        player.stop()
        player.stream = null
    music_kind_by_slot.erase(slot_index)

func _stop_all_character_music() -> void:
    for slot_key in music_player_by_slot.keys():
        _stop_character_music(int(slot_key))

func _ensure_character_music_player(slot_index: int) -> AudioStreamPlayer:
    var existing = music_player_by_slot.get(slot_index) as AudioStreamPlayer
    if existing != null and is_instance_valid(existing):
        return existing
    var player := AudioStreamPlayer.new()
    player.name = "CharacterMusicPlayer%d" % (slot_index + 1)
    add_child(player)
    music_player_by_slot[slot_index] = player
    player.finished.connect(_on_character_music_finished.bind(slot_index))
    return player

func _on_character_music_finished(slot_index: int) -> void:
    music_kind_by_slot.erase(slot_index)

func _on_character_sound_enabled_changed(character_uuid: int, enabled: bool) -> void:
    for slot_key in game_scenes_by_slot.keys():
        var slot_index := int(slot_key)
        if character_uuid_for_slot(slot_index) != character_uuid:
            continue
        if enabled:
            _sync_character_music(slot_index)
        else:
            _stop_character_music(slot_index)
        return

func character_uuid_for_slot(slot_index: int) -> int:
    var game_scene := _valid_game_scene(slot_index)
    if game_scene == null or not game_scene.has_method("get_character_uuid"):
        return 0
    return int(game_scene.get_character_uuid())

func _flush_queued_floating_message() -> void:
    if not has_queued_floating_message:
        return
    var message := queued_floating_message
    var color := queued_floating_message_color
    queued_floating_message = ""
    queued_floating_message_color = Color.WHITE
    has_queued_floating_message = false
    _show_floating_message_now(message, color)

# Node2D 的 `_draw()` 只负责绘制窗口级调试线框和辅助标注.
# 这里不使用额外 UI 节点, 是为了让调试图形纯粹作为视觉提示, 不参与鼠标命中和输入分发.
func _draw() -> void:
    if not GTrayConfig.get_window_debug_border_enabled():
        return

    var half_width: float = Constants.DEBUG_BORDER_WIDTH * 0.5
    var current_window_size: Vector2i = DisplayServer.window_get_size()
    var window_size: Vector2 = Vector2(float(current_window_size.x), float(current_window_size.y))
    var border_rect: Rect2 = Rect2(
        Vector2(half_width, half_width),
        window_size - Vector2(Constants.DEBUG_BORDER_WIDTH, Constants.DEBUG_BORDER_WIDTH)
    )
    draw_rect(border_rect, Constants.DEBUG_BORDER_COLOR, false, Constants.DEBUG_BORDER_WIDTH)
    GMainWindowGuideDrawer.draw_guides(self, window_size)
    if current_scene is CombatScene:
        GMainWindowGuideDrawer.draw_attack_points(
            self,
            (current_scene as CombatScene).get_debug_attack_points(),
            window_size
        )

# `_unhandled_input()` 只接收没有被业务 UI 消费的输入事件.
# 例如 game 里的按钮和输入框会先拿到鼠标事件; 如果它们没有处理, 才会轮到 MainWindow.
# 这里把“窗口范围内空白区域拖拽”视为窗口级行为, 最终交给 WindowController 移动真实 OS 窗口.
# 红色调试边框只是帮助观察窗口范围, 是否显示红边不影响拖拽区域.
func _unhandled_input(event: InputEvent) -> void:
    if not (event is InputEventMouseButton):
        return

    var mouse_event: InputEventMouseButton = event as InputEventMouseButton
    if mouse_event.button_index != MOUSE_BUTTON_LEFT or not mouse_event.pressed:
        return

    # 当前窗口会随托盘缩放改变真实尺寸; 只有事件坐标仍在真实窗口矩形内,
    # 且事件没有被业务 UI 消费, 才允许拖动整个 OS 窗口.
    var current_window_size: Vector2i = DisplayServer.window_get_size()
    var window_rect: Rect2 = Rect2(
        Vector2.ZERO,
        Vector2(float(current_window_size.x), float(current_window_size.y))
    )
    if not window_rect.has_point(mouse_event.position):
        return

    window_controller.start_drag()
    set_process(true)
    get_viewport().set_input_as_handled()

# 主窗口只在拖拽期间开启逐帧处理.
# WindowController 负责移动和吸附真实窗口, GTrayConfig 负责保存最终位置.
func _process(_delta: float) -> void:
    if window_controller == null or not window_controller.is_drag_active():
        set_process(false)
        return

    if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
        window_controller.update_drag()
        return

    var final_position := window_controller.finish_drag()
    if character_window_manager != null:
        final_position = character_window_manager.snap_main_window(final_position, DisplayServer.window_get_size())
        window_controller.set_position(final_position)
    assert(GTrayConfig.set_window_position(final_position), "保存窗口拖拽位置失败, 请检查 tray.yaml.")
    set_process(false)

# 统一设置主窗口透明行为.
# project.godot 已经提供同样的默认值, 这里再次设置是为了从测试场景或编辑器运行回主场景时恢复透明窗口状态.
# DisplayServer 操作的是真实 OS 窗口;
func _configure_window() -> void:
    # 让 root viewport 支持透明背景. 没有这一句, 即使窗口透明, 画布也可能被默认底色填满.
    get_viewport().transparent_bg = true
    # 设置默认清屏颜色为完全透明. Color 的第四个参数是 alpha, 0 表示完全透明.
    RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))
    # 确保主窗口是普通窗口模式, 而不是最小化、全屏或其他模式.
    DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
    # 先设置真实系统窗口的最大尺寸. WindowController 初始化后会按托盘缩放配置应用最终尺寸.
    DisplayServer.window_set_size(Constants.WINDOW_SIZE)
    # 无边框窗口没有系统标题栏和边框, 更接近桌面宠物/透明应用的显示方式.
    DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
    # 禁止用户直接拖动系统边框缩放窗口, 保持 UI 布局和设计尺寸一致.
    DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_RESIZE_DISABLED, true)
    # 主桌宠窗口默认永远置顶, 避免被 普通应用窗口盖住.
    DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
    # 开启窗口透明标志, 让透明像素可以透出桌面.
    DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_TRANSPARENT, true)
    # 当前模式只管理 Constants.WINDOW_SIZE 指定的主窗口范围.
    window_controller.initialize_window()

# 递归处理当前业务页下的 Control.
# Button、LineEdit、Slider 等真正可交互控件保留默认行为; 容器和标签这类布局控件改为 MOUSE_FILTER_PASS.
# 这样 game 页里的按钮仍然优先响应, 但空白区域不会被普通 Control 截断, 可以冒泡到 MainWindow 拖动整个窗口.
func _set_passive_controls_to_pass(node: Node) -> void:
    if node is Control:
        var control: Control = node as Control
        var is_interactive_control := (
            control is BaseButton
            or control is LineEdit
            or control is TextEdit
            or control is Range
        )
        if not is_interactive_control:
            control.mouse_filter = Control.MOUSE_FILTER_PASS

    for child in node.get_children():
        _set_passive_controls_to_pass(child)

func _valid_game_scene(slot_index: int) -> Node:
    if not game_scenes_by_slot.has(slot_index):
        return null

    var game_scene = game_scenes_by_slot[slot_index]
    if game_scene != null and is_instance_valid(game_scene):
        return game_scene

    game_scenes_by_slot.erase(slot_index)
    return null

func _valid_combat_scene(slot_index: int) -> Node:
    if not combat_scenes_by_slot.has(slot_index):
        return null

    var combat_scene = combat_scenes_by_slot[slot_index]
    if combat_scene != null and is_instance_valid(combat_scene):
        return combat_scene

    combat_scenes_by_slot.erase(slot_index)
    return null

func _hide_all_character_scenes() -> void:
    for slot_key in game_scenes_by_slot.keys():
        var game_scene := _valid_game_scene(int(slot_key))
        if game_scene != null:
            _set_scene_visible(game_scene, false)
    for slot_key in combat_scenes_by_slot.keys():
        var combat_scene := _valid_combat_scene(int(slot_key))
        if combat_scene != null:
            _set_scene_visible(combat_scene, false)

func _hide_character_scenes_for_slot(slot_index: int) -> void:
    var game_scene := _valid_game_scene(slot_index)
    if game_scene != null:
        _set_scene_visible(game_scene, false)
    var combat_scene := _valid_combat_scene(slot_index)
    if combat_scene != null:
        _set_scene_visible(combat_scene, false)


func _set_scene_visible(scene: Node, next_visible: bool) -> void:
    if scene is CanvasItem:
        var canvas_item := scene as CanvasItem
        canvas_item.visible = next_visible

func _free_current_transient_scene() -> void:
    if current_scene == null or not is_instance_valid(current_scene):
        current_scene = null
        current_scene_path = ""
        return

    if current_scene_path == Constants.GAME_SCENE:
        return

    _free_scene(current_scene)
    current_scene = null
    current_scene_path = ""

func _free_scene(scene: Node) -> void:
    if scene == null or not is_instance_valid(scene):
        return

    if scene.get_parent() == content_root:
        content_root.remove_child(scene)
    scene.queue_free()

# 创建或返回内部窗口控制器.
# 这个控制器必须挂在 MainWindow 下, 才能在主窗口生命周期内处理拖拽、缩放、透明度和点击穿透状态.
func _ensure_window_controller() -> WindowController:
    if window_controller != null and is_instance_valid(window_controller):
        return window_controller

    window_controller = WindowController.new()
    window_controller.name = "WindowController"
    add_child(window_controller)
    return window_controller

func _ensure_character_window_manager() -> CharacterWindowManager:
    if character_window_manager != null and is_instance_valid(character_window_manager):
        return character_window_manager
    character_window_manager = CharacterWindowManager.new()
    character_window_manager.name = "CharacterWindowManager"
    add_child(character_window_manager)
    character_window_manager.initialize(self)
    return character_window_manager

func _transition_controller_for_slot(slot_index: int) -> CombatTransitionController:
    if character_window_manager != null:
        var controller := character_window_manager.transition_controller_for_slot(slot_index)
        if controller != null:
            return controller
    return combat_transition_controller

func set_active_scene_for_independent_window(slot_index: int) -> void:
    active_character_slot_index = slot_index
    var combat_scene := _valid_combat_scene(slot_index)
    if combat_scene != null:
        current_scene = combat_scene
        current_scene_path = Constants.COMBAT_SCENE
    else:
        current_scene = _valid_game_scene(slot_index)
        current_scene_path = Constants.GAME_SCENE if current_scene != null else ""
    _sync_visible_combat_music()
    queue_redraw()

func set_character_scene_visible(scene: Node, next_visible: bool) -> void:
    _set_scene_visible(scene, next_visible)

func apply_character_window_scale(value: float) -> void:
    if character_window_manager != null:
        character_window_manager.apply_scale(value)

func apply_character_window_opacity(value: float) -> void:
    if character_window_manager != null:
        character_window_manager.apply_opacity(value)

func apply_character_window_click_through(enabled: bool) -> void:
    if character_window_manager != null:
        character_window_manager.apply_click_through(enabled)

func apply_character_window_debug_border(enabled: bool) -> void:
    if character_window_manager != null:
        character_window_manager.apply_debug_border(enabled)

func set_character_windows_hidden(hidden: bool) -> void:
    if character_window_manager != null:
        character_window_manager.set_hidden(hidden)

func _ensure_combat_transition_controller() -> CombatTransitionController:
    if combat_transition_controller != null and is_instance_valid(combat_transition_controller):
        return combat_transition_controller

    combat_transition_controller = CombatTransitionController.new()
    combat_transition_controller.name = "CombatTransitionController"
    add_child(combat_transition_controller)
    return combat_transition_controller
