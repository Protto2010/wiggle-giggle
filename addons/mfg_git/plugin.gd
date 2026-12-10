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
var _fetch_timer: Timer
var _fetching := false
var _conflict_dialog: ConfirmationDialog
var _conflict_rows: VBoxContainer
var _conflict_push_after := true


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
	_files_label.size.x = box.custom_minimum_size.x  # or the first popup is taller than the screen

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
	_result_text.size.x = rbox.custom_minimum_size.x

	# Clash dialog: pick whose version of each file to keep.
	_conflict_dialog = ConfirmationDialog.new()
	_conflict_dialog.title = "You and someone else changed the same file"
	_conflict_dialog.ok_button_text = "Keep these & Push"
	_conflict_dialog.cancel_button_text = "Undo (change nothing)"
	var cbox := VBoxContainer.new()
	cbox.custom_minimum_size = Vector2(520, 0) * EditorInterface.get_editor_scale()
	var ctext := Label.new()
	ctext.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ctext.text = "Pick which version to keep for each file. Scenes can't be blended, so it's one or the other.\nNothing is lost: your version is also saved on the server as a backup branch first."
	cbox.add_child(ctext)
	_conflict_rows = VBoxContainer.new()
	cbox.add_child(_conflict_rows)
	_conflict_dialog.add_child(cbox)
	_conflict_dialog.confirmed.connect(_do_resolve)
	_conflict_dialog.canceled.connect(_do_abort)
	EditorInterface.get_base_control().add_child(_conflict_dialog)
	ctext.size.x = cbox.custom_minimum_size.x

	_fetch_timer = Timer.new()
	_fetch_timer.wait_time = 90.0
	_fetch_timer.timeout.connect(_bg_fetch)
	add_child(_fetch_timer)
	_fetch_timer.start()
	_bg_fetch.call_deferred()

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
	while _fetching:
		OS.delay_msec(20)
	for n in [_bar, _push_dialog, _result_dialog, _conflict_dialog]:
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
	if GitOps.merging():
		_status.text = "unfinished merge!"
		if not _conflict_dialog.visible:
			_show_conflicts(GitOps.conflicted_files(), false)
		return
	var parts: PackedStringArray = []
	if st.changed.size() > 0:
		parts.append("%d changed" % st.changed.size())
	if st.ahead > 0:
		parts.append("%d to send" % st.ahead)
	if st.behind > 0:
		parts.append("%d to get - Pull!" % st.behind)
	_pull_btn.text = "Pull" if st.behind == 0 else "Pull (%d)" % st.behind
	_status.text = ", ".join(parts) if parts.size() > 0 else "up to date"
	_push_btn.text = "Push" if st.changed.size() + st.ahead == 0 else "Push (%d)" % (st.changed.size() + st.ahead)


func _set_busy(on: bool, what: String = "") -> void:
	_busy = on
	_pull_btn.disabled = on
	_push_btn.disabled = on
	if on:
		_status.text = what


func _save_all() -> void:
	EditorInterface.save_all_scenes()
	EditorInterface.get_script_editor().save_all_scripts()


func _bg_fetch() -> void:
	if _busy or _fetching:
		return
	_fetching = true
	WorkerThreadPool.add_task(func():
		GitOps.fetch()
		_fetch_done.call_deferred())


func _fetch_done() -> void:
	_fetching = false
	_refresh_status()


func _wait_fetch() -> void:
	while _fetching:  # two gits at once fight over the repo lock
		await get_tree().process_frame


func _on_pull() -> void:
	if _busy:
		return
	await _wait_fetch()
	_save_all()
	_set_busy(true, "Pulling...")
	_run_in_thread(func(): return GitOps.pull())


func _on_push() -> void:
	if _busy:
		return
	await _wait_fetch()
	_save_all()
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
	if result.get("conflict", false):
		_set_busy(false)
		_show_conflicts(result.files, result.get("push_after", false))
		return
	var changed: PackedStringArray = result.get("changed_files", PackedStringArray())
	if not changed.is_empty():
		result.todo = await _load_changes(changed)
	_set_busy(false)
	_show_result(result)
	_refresh_status()


## Godot keeps open scenes and scripts in memory. Without this, the next save would put the
## old versions back over the ones that just came in.
## Returns what the user still has to do by hand, or "".
func _load_changes(changed: PackedStringArray) -> String:
	await _wait_for_import()
	EditorInterface.get_resource_filesystem().scan_sources()
	await _wait_for_import()  # a scene can't load until the art it uses is imported

	# Scripts before scenes: a scene loaded with an old script loses its new exported values.
	var reopen_project := false
	var refresh_tabs := true
	for path in changed:
		if path == "res://project.godot" or path.begins_with("res://addons/"):
			reopen_project = true  # already in use, so they can't be swapped safely
			if path.begins_with("res://addons/mfg_git/"):
				refresh_tabs = false  # reloading this script would stop it halfway through
		elif path.get_extension() == "gd" and ResourceLoader.has_cached(path) and FileAccess.file_exists(path):
			var script: GDScript = load(path)
			script.source_code = FileAccess.get_file_as_string(path)
			script.reload(true)
	if refresh_tabs:
		EditorInterface.get_script_editor().reload_open_files()

	var edited: PackedStringArray = []
	var unsaved := EditorInterface.get_unsaved_scenes()
	for path in EditorInterface.get_open_scenes():
		if path in changed and FileAccess.file_exists(path):
			if path in unsaved:
				edited.append(path.get_file())
			else:
				EditorInterface.reload_scene_from_path(path)

	var todo: PackedStringArray = []
	if not edited.is_empty():
		todo.append("Someone else changed %s, and you edited it while this was running, so it wasn't reloaded.\nChoose Scene > Reload Saved Scene now, then redo your last edit. If you save first, you'll overwrite their changes." % ", ".join(edited))
	if reopen_project:
		todo.append("Project settings or add-ons changed too. Choose Project > Reload Current Project to load them.\nIf you change a setting first, you'll overwrite theirs.")
	return "\n\n".join(todo)


func _wait_for_import() -> void:
	var fs := EditorInterface.get_resource_filesystem()
	var idle_frames := 0
	while idle_frames < 5:  # one step can start a moment after another ends
		await get_tree().process_frame
		idle_frames = 0 if fs.is_scanning() or fs.is_importing() else idle_frames + 1


func _show_result(result: Dictionary) -> void:
	var ok: bool = result.get("ok", false)
	var todo: String = result.get("todo", "")
	if ok and todo == "":
		EditorInterface.get_editor_toaster().push_toast(str(result.message), EditorToaster.SEVERITY_INFO)
		print("[MFG git] ", result.message)
		return
	_result_dialog.title = "Git: one more step" if ok else "Git: something went wrong"
	_result_text.text = (str(result.get("message", "Something went wrong.")) + "\n\n" + todo).strip_edges()
	_result_log.text = "" if ok else str(result.get("log", ""))
	_result_log.visible = _result_log.text.strip_edges() != ""
	_result_dialog.popup_centered()


func _show_conflicts(files: PackedStringArray, push_after: bool) -> void:
	_conflict_push_after = push_after
	_conflict_dialog.ok_button_text = "Keep these & Push" if push_after else "Keep these"
	for c in _conflict_rows.get_children():
		c.queue_free()
	for f in files:
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = f
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var opt := OptionButton.new()
		opt.add_item("Keep mine")
		opt.add_item("Keep theirs (server)")
		opt.set_meta("path", f)
		row.add_child(opt)
		_conflict_rows.add_child(row)
	_conflict_dialog.reset_size()
	_conflict_dialog.popup_centered()


func _do_resolve() -> void:
	var choices := {}
	for row in _conflict_rows.get_children():
		var opt: OptionButton = row.get_child(1)
		choices[opt.get_meta("path")] = "mine" if opt.selected == 0 else "theirs"
	var push_after := _conflict_push_after
	_set_busy(true, "Merging...")
	_run_in_thread(func(): return GitOps.resolve(choices, push_after))


func _do_abort() -> void:
	GitOps.abort_merge()
	EditorInterface.get_editor_toaster().push_toast("Merge undone. Your work is untouched (it's still committed locally).", EditorToaster.SEVERITY_INFO)
	_refresh_status()
