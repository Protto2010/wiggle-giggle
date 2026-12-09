@tool
extends RefCounted
## Runs the system's git for the Pull / Push toolbar buttons.
## Everything here is blocking: call it from a thread, not the editor UI.

const AUTH_HINT := "Git doesn't have a working login for the server saved on this computer.\nRun the setup command from the guide once (it saves your login), then try again."


static func _setup_env() -> void:
	# Godot started from the Dock/Start menu gets a tiny PATH, so git-lfs etc. go missing.
	var home := OS.get_environment("HOME")
	var path := OS.get_environment("PATH")
	var extra: PackedStringArray = []
	match OS.get_name():
		"macOS":
			extra = ["/opt/homebrew/bin", "/usr/local/bin", home + "/.local/bin"]
		"Windows":
			extra = ["C:\\Program Files\\Git\\cmd", OS.get_environment("LOCALAPPDATA") + "\\Programs\\Git\\cmd"]
		_:
			extra = [home + "/.local/bin", "/usr/local/bin"]
	var sep := ";" if OS.get_name() == "Windows" else ":"
	for p in extra:
		if not (sep + path + sep).contains(sep + p + sep):
			path = p + sep + path
	OS.set_environment("PATH", path)
	OS.set_environment("GIT_TERMINAL_PROMPT", "0")
	OS.set_environment("LC_ALL", "C")  # English git messages, so errors can be recognised


static func git_bin() -> String:
	match OS.get_name():
		"macOS":
			for p in ["/opt/homebrew/bin/git", "/usr/local/bin/git", "/usr/bin/git"]:
				if FileAccess.file_exists(p):
					return p
		"Windows":
			for p in ["C:/Program Files/Git/cmd/git.exe", OS.get_environment("LOCALAPPDATA") + "/Programs/Git/cmd/git.exe"]:
				if FileAccess.file_exists(p):
					return p
	return "git"


static func repo_dir() -> String:
	return ProjectSettings.globalize_path("res://").trim_suffix("/")


## Returns {code: int, out: String}.
static func run(args: PackedStringArray) -> Dictionary:
	_setup_env()
	var full: PackedStringArray = ["-C", repo_dir()]
	full.append_array(args)
	var output: Array = []
	var code := OS.execute(git_bin(), full, output, true)
	var text := ""
	for o in output:
		text += str(o)
	return {"code": code, "out": text.strip_edges(false, true)}


## Local-only, no network. {ok, changed: PackedStringArray, ahead: int, behind: int, branch: String}
static func status() -> Dictionary:
	var s := run(["-c", "core.quotepath=false", "status", "--porcelain", "--untracked-files=all"])
	if s.code != 0:
		return {"ok": false, "error": s.out}
	var changed: PackedStringArray = []
	for line in s.out.split("\n", false):
		changed.append(line.substr(3).strip_edges())
	var ahead := 0
	var behind := 0
	var c := run(["rev-list", "--left-right", "--count", "HEAD...@{u}"])
	if c.code == 0:
		var parts: PackedStringArray = c.out.split("\t", false)
		if parts.size() == 2:
			ahead = int(parts[0])
			behind = int(parts[1])
	var b := run(["symbolic-ref", "--short", "HEAD"])
	return {"ok": true, "changed": changed, "ahead": ahead, "behind": behind, "branch": b.out if b.code == 0 else "?"}


static func _explain(out: String) -> String:
	var low := out.to_lower()
	if low.contains("authentication failed") or low.contains("could not read username") or low.contains("401") or low.contains("terminal prompts disabled"):
		return AUTH_HINT
	if low.contains("would be overwritten"):
		return "You have unsaved/uncommitted edits to files that someone else also changed.\nClick Push first (it commits your work and merges), then try again."
	if low.contains("please tell me who you are") or low.contains("user.email"):
		return "Git doesn't know your name yet. Run the setup command from the guide once, then try again."
	if low.contains("git-lfs") and low.contains("not found"):
		return "Git LFS isn't installed. Run the setup command from the guide once, then try again."
	if low.contains("could not resolve host") or low.contains("failed to connect"):
		return "Can't reach the server. Check your internet."
	return ""


static func _fail(trace: String, out: String, fallback: String) -> Dictionary:
	var why := _explain(out)
	return {"ok": false, "message": why if why != "" else fallback, "log": trace}


## res:// paths of the files that differ between two commits.
static func _changed_between(before: String, after: String) -> PackedStringArray:
	var paths: PackedStringArray = []
	if before != after:
		var d := run(["-c", "core.quotepath=false", "diff", "--name-only", "--relative", before, after])
		for line in d.out.split("\n", false):
			paths.append("res://" + line.strip_edges())
	return paths


## Merge the server's changes in. Returns {ok, message, log, changed_files: PackedStringArray}.
static func pull() -> Dictionary:
	var trace := ""
	var before: String = run(["rev-parse", "HEAD"]).out
	var r := run(["pull", "--no-rebase", "--no-edit"])
	trace += "$ git pull\n" + r.out + "\n"
	if r.code != 0:
		var conflicts: String = run(["diff", "--name-only", "--diff-filter=U"]).out
		if conflicts != "":
			run(["merge", "--abort"])
			return {"ok": false, "log": trace, "message": "You and someone else changed the same file(s):\n\n" + conflicts + "\n\nNothing was lost: the merge was undone and your work is still here.\nAsk Demir to help merge these."}
		return _fail(trace, r.out, "Pull failed. Details below.")
	run(["lfs", "pull"])
	var after: String = run(["rev-parse", "HEAD"]).out
	return {"ok": true, "log": trace, "changed_files": _changed_between(before, after),
		"message": "Got the latest changes." if before != after else "Already up to date."}


## Commit everything (if anything changed), merge the server's changes, push.
static func push(message: String) -> Dictionary:
	var trace := ""
	var st := status()
	if not st.get("ok", false):
		return {"ok": false, "message": "This folder isn't a git project.", "log": str(st.get("error", ""))}
	var committed := false
	if st.changed.size() > 0:
		var a := run(["add", "-A"])
		trace += "$ git add -A\n" + a.out + "\n"
		if a.code != 0:
			return _fail(trace, a.out, "Couldn't stage your files. Details below.")
		var msg := message.strip_edges()
		if msg == "":
			msg = "Update"
		var c := run(["commit", "-m", msg])
		trace += "$ git commit\n" + c.out + "\n"
		if c.code != 0:
			return _fail(trace, c.out, "Commit failed. Details below.")
		committed = true
	var p := pull()
	trace += p.log
	if not p.ok:
		p.log = trace
		if committed:
			p.message = "Your work is committed on this computer, but it wasn't sent:\n\n" + p.message
		return p
	var u := run(["push"])
	trace += "$ git push\n" + u.out + "\n"
	if u.code != 0:
		var failed := _fail(trace, u.out, "Push failed. Your work is committed on this computer. Details below.")
		failed.changed_files = p.changed_files  # the merge before it still changed files
		return failed
	if u.out.contains("Everything up-to-date") and not committed:
		return {"ok": true, "log": trace, "changed_files": p.changed_files, "message": "Nothing new to send. " + p.message}
	return {"ok": true, "log": trace, "changed_files": p.changed_files, "message": "Sent! Everyone can Pull your work now."}
