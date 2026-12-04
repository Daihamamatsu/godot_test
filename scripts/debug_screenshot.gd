extends Node
## 実行中のゲーム画面を、描画完了後にPNGへ保存する開発用デバッグ機能。

const DEFAULT_CAPTURE_PATH := "user://debug_screenshot.png"
const DEFAULT_WAIT_FRAMES := 3

var _capture_path := DEFAULT_CAPTURE_PATH
var _wait_frames := DEFAULT_WAIT_FRAMES
var _quit_after_capture := false
var _capture_in_progress := false


func _ready() -> void:
	_parse_arguments()
	_capture_after_render()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F12:
		_capture_after_render()


func _parse_arguments() -> void:
	for argument in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if argument.begins_with("--capture-path="):
			_capture_path = argument.trim_prefix("--capture-path=")
		elif argument.begins_with("--capture-frame="):
			_wait_frames = maxi(1, argument.trim_prefix("--capture-frame=").to_int())
		elif argument == "--capture-screen-quit":
			_quit_after_capture = true


func _capture_after_render() -> void:
	if _capture_in_progress:
		return
	_capture_in_progress = true
	for _frame in _wait_frames:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var error := image.save_png(_capture_path)
	if error != OK:
		push_error("Debug screenshot save failed: %s (%s)" % [_capture_path, error])
		_capture_in_progress = false
		return
	print("DEBUG SCREENSHOT SAVED: %s (%dx%d)" % [_capture_path, image.get_width(), image.get_height()])
	_capture_in_progress = false
	if _quit_after_capture:
		get_tree().quit()