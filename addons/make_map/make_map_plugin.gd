@tool
extends EditorPlugin

const MAIN_SCENE := preload("res://addons/make_map/make.map.v2.tscn")

var main_screen: Control

func _enter_tree() -> void:
    main_screen = MAIN_SCENE.instantiate() as Control
    EditorInterface.get_editor_main_screen().add_child(main_screen)
    main_screen.set_meta("make_map_editor_plugin", self)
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
    if main_screen != null:
        main_screen.visible = visible
        if visible and main_screen.has_method("activate_editor"):
            main_screen.call("activate_editor")

func _get_plugin_name() -> String:
    return "地图"

func _get_plugin_icon() -> Texture2D:
    return load("res://addons/make_map/icon.svg") as Texture2D
