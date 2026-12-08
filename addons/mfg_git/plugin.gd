@tool
extends EditorPlugin
## Adds "Pull" and "Push" buttons to the editor's top bar.
##   Pull: get everyone's latest changes from the server.
##   Push: save, commit everything with a message, merge the server's changes, send.

const GitOps := preload("res://addons/mfg_git/git_ops.gd")

var _bar: HBoxContainer
var _pull_btn: Button
var _push_btn: Button
var _status: Label
var _push_dialog: ConfirmationDialog
var _msg_edit: LineEdit
var _files_label: Label
var _result_dialog: AcceptDialog
var _result_text: Label
var _result_log: TextEdit
var _thread: Thread
var _busy := false
var _timer: Timer


func _enter_tree() -> void:
	var theme := EditorInterface.get_editor_theme()
	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override("separation", 4)

	_pull_btn = Button.new()
	_pull_btn.text = "Pull"
	_pull_btn.tooltip_text = "Get everyone's latest changes from the server"
	_pull_btn.icon = theme.get_icon("MoveDown", "EditorIcons")
	_pull_btn.flat = true
	_pull_btn.pressed.connect(_on_pull)
	_bar.add_child(_pull_btn)

	_push_btn = Button.new()
	_push_btn.text = "Push"
	_push_btn.tooltip_text = "Save, commit your changes and send them to the server"
	_push_btn.icon = theme.get_icon("MoveUp", "EditorIcons")
	_push_btn.flat = true
	_push_btn.pressed.connect(_on_push)
	_bar.add_child(_push_btn)

	_status = Label.new()
	_status.add_theme_color_override("font_color", theme.get_color("font_disabled_color", "Editor"))
	_bar.add_child(_status)

	add_control_to_container(CONTAINER_TOOLBAR, _bar)

	# Push dialog: commit message + list of changed files.
	_push_dialog = ConfirmationDialog.new()
	_push_dialog.title = "Push your work"
	_push_dialog.ok_button_text = "Commit & Push"
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(460, 0) * EditorInterface.get_editor_scale()
	var hint := Label.new()
	hint.text = "What did you change?"
	box.add_child(hint)
	_msg_edit = LineEdit.new()
	_msg_edit.placeholder_text = "e.g. Added player jump"
	box.add_child(_msg_edit)
	_files_label = Label.new()
	_files_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_files_label.add_theme_color_override("font_color", theme.get_color("font_disabled_color", "Editor"))
	box.add_child(_files_label)
	_push_dialog.add_child(box)
	_push_dialog.register_text_enter(_msg_edit)
	_push_dialog.confirmed.connect(_do_push)
	EditorInterface.get_base_control().add_child(_push_dialog)

	# Result dialog for errors (successes use a toast).
	_result_dialog = AcceptDialog.new()
	var rbox := VBoxContainer.new()
	rbox.custom_minimum_size = Vector2(560, 0) * EditorInterface.get_editor_scale()
	_result_text = Label.new()
	_result_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rbox.add_child(_result_text)
	_result_log = TextEdit.new()
	_result_log.editable = false
	_result_log.custom_minimum_size = Vector2(0, 200) * EditorInterface.get_editor_scale()
	rbox.add_child(_result_log)
	_result_dialog.add_child(rbox)
	EditorInterface.get_base_control().add_child(_result_dialog)

	_timer = Timer.new()
	_timer.wait_time = 20.0
	_timer.timeout.connect(_refresh_status)
	add_child(_timer)
	_timer.start()
	_refresh_status()


func _exit_tree() -> void:
	if _thread and _thread.is_started():
		_thread.wait_to_finish()
	remove_control_from_container(CONTAINER_TOOLBAR, _bar)
	for n in [_bar, _push_dialog, _result_dialog]:
		if is_instance_valid(n):
			n.queue_free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and _status:
		_refresh_status()


func _refresh_status() -> void:
	if _busy:
		return
	var st := GitOps.status()
	if not st.get("ok", false):
		_status.text = "(not a git project)"
		return
	var parts: PackedStringArray = []
	if st.changed.size() > 0:
		parts.append("%d changed" % st.changed.size())
	if st.ahead > 0:
		parts.append("%d to send" % st.ahead)
	if st.behind > 0:
		parts.append("%d to get" % st.behind)
	_status.text = ", ".join(parts) if parts.size() > 0 else "up to date"
	_push_btn.text = "Push" if st.changed.size() + st.ahead == 0 else "Push (%d)" % (st.changed.size() + st.ahead)


func _set_busy(on: bool, what: String = "") -> void:
	_busy = on
	_pull_btn.disabled = on
	_push_btn.disabled = on
	if on:
		_status.text = what


func _on_pull() -> void:
	if _busy:
		return
	EditorInterface.save_all_scenes()
	_set_busy(true, "Pulling...")
	_run_in_thread(func(): return GitOps.pull())


func _on_push() -> void:
	if _busy:
		return
	EditorInterface.save_all_scenes()
	var st := GitOps.status()
	if not st.get("ok", false):
		_show_result({"ok": false, "message": "This folder isn't a git project.", "log": str(st.get("error", ""))})
		return
	var lines: PackedStringArray = []
	for f in st.changed.slice(0, 12):
		lines.append("  " + f)
	if st.changed.size() > 12:
		lines.append("  ...and %d more" % (st.changed.size() - 12))
	var info := ""
	if st.changed.size() > 0:
		info = "Will commit %d file(s):\n%s" % [st.changed.size(), "\n".join(lines)]
	else:
		info = "No new file changes."
	if st.ahead > 0:
		info += "\n%d earlier commit(s) are also waiting to be sent." % st.ahead
	_files_label.text = info
	_msg_edit.text = ""
	_msg_edit.editable = st.changed.size() > 0
	_msg_edit.placeholder_text = "e.g. Added player jump" if st.changed.size() > 0 else "(nothing to commit, will just sync)"
	_push_dialog.ok_button_text = "Commit & Push" if st.changed.size() > 0 else "Sync"
	_push_dialog.popup_centered()
	_msg_edit.grab_focus()


func _do_push() -> void:
	var msg := _msg_edit.text
	_set_busy(true, "Pushing...")
	_run_in_thread(func(): return GitOps.push(msg))


func _run_in_thread(job: Callable) -> void:
	_thread = Thread.new()
	_thread.start(func():
		var result: Dictionary = job.call()
		_finish.call_deferred(result))


func _finish(result: Dictionary) -> void:
	if _thread:
		_thread.wait_to_finish()
		_thread = null
	_set_busy(false)
	if result.get("changed_files", false):
		EditorInterface.get_resource_filesystem().scan()
	_show_result(result)
	_refresh_status()


func _show_result(result: Dictionary) -> void:
	if result.get("ok", false):
		EditorInterface.get_editor_toaster().push_toast(str(result.message), EditorToaster.SEVERITY_INFO)
		print("[MFG git] ", result.message)
		return
	_result_dialog.title = "Git: something went wrong"
	_result_text.text = str(result.get("message", "Something went wrong."))
	_result_log.text = str(result.get("log", ""))
	_result_log.visible = _result_log.text.strip_edges() != ""
	_result_dialog.popup_centered()
