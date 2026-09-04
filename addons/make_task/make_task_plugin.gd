@tool
extends EditorPlugin

const MAIN_SCENE := preload("res://addons/make_task/make.task.tscn")

var main_screen: Control

# 插件只在Godot编辑器主屏中挂载任务资料浏览器, 不注册到游戏主场景或Autoload.
# 因此启用插件不会改变正式客户端运行时的配置加载顺序和业务行为.
func _enter_tree() -> void:
    main_screen = MAIN_SCENE.instantiate() as Control
    EditorInterface.get_editor_main_screen().add_child(main_screen)
    _make_visible(false)

func _exit_tree() -> void:
    if main_screen != null and is_instance_valid(main_screen):
        if main_screen.has_method("shutdown_editor"):
            main_screen.call("shutdown_editor")
        main_screen.free()
    main_screen = null

func _has_main_screen() -> bool:
    return true

func _make_visible(visible: bool) -> void:
    if main_screen == null:
        return
    main_screen.visible = visible
    if visible and main_screen.has_method("activate_editor"):
        main_screen.call("activate_editor")

func _get_plugin_name() -> String:
    return "任务"
