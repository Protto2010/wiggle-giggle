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


## True while a merge is half done (e.g. someone ran `git pull` in a terminal and it clashed).
static func merging() -> bool:
	return run(["rev-parse", "-q", "--verify", "MERGE_HEAD"]).code == 0


static func conflicted_files() -> PackedStringArray:
	return run(["-c", "core.quotepath=false", "diff", "--name-only", "--diff-filter=U"]).out.split("\n", false)


## Background check of the server, so "N to get" shows before anyone presses Pull.
static func fetch() -> void:
	run(["fetch", "--quiet", "origin"])


## Merge the server's changes in. Returns {ok, message, log, changed_files}.
## On a clash the merge is left open and {conflict: true, files} is returned,
## so the editor can ask, file by file, whose version to keep.
static func pull() -> Dictionary:
	var trace := ""
	if merging():
		return {"ok": false, "conflict": true, "files": conflicted_files(), "log": trace}
	var before: String = run(["rev-parse", "HEAD"]).out
	var r := run(["pull", "--no-rebase", "--no-edit"])
	trace += "$ git pull\n" + r.out + "\n"
	if r.code != 0:
		var files := conflicted_files()
		if not files.is_empty():
			return {"ok": false, "conflict": true, "files": files, "log": trace, "before": before}
		return _fail(trace, r.out, "Pull failed. Details below.")
	run(["lfs", "pull"])
	var after: String = run(["rev-parse", "HEAD"]).out
	return {"ok": true, "log": trace, "changed_files": _changed_between(before, after),
		"message": "Got the latest changes." if before != after else "Already up to date."}


static func abort_merge() -> void:
	run(["merge", "--abort"])


static func _who() -> String:
	var n: String = run(["config", "user.name"]).out.strip_edges().to_lower()
	var safe := ""
	for ch in n:
		safe += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "-"
	return safe if safe != "" else "someone"


## Finish an open merge. choices: {path: "mine" | "theirs"}.
## Your own commit is first copied to a backup branch on the server, so whichever
## version loses can always be got back. Then the merge is committed and pushed.
static func resolve(choices: Dictionary, push_after: bool) -> Dictionary:
	var trace := ""
	var before: String = run(["rev-parse", "HEAD"]).out
	var backup := "backup/%s-%s" % [_who(), Time.get_datetime_string_from_system().replace(":", "").replace("T", "-")]
	var b := run(["push", "origin", "HEAD:refs/heads/" + backup])
	trace += "$ git push origin HEAD:" + backup + "\n" + b.out + "\n"
	for path in choices:
		var side: String = "--ours" if choices[path] == "mine" else "--theirs"
		var c := run(["checkout", side, "--", path])
		if c.code != 0:  # that side deleted the file
			run(["rm", "-q", "--", path])
		else:
			run(["add", "--", path])
	var left := conflicted_files()
	if not left.is_empty():
		return {"ok": false, "log": trace, "message": "Still unresolved:\n" + "\n".join(left)}
	var m := run(["commit", "--no-edit"])
	trace += "$ git commit\n" + m.out + "\n"
	if m.code != 0:
		return _fail(trace, m.out, "Couldn't finish the merge. Details below.")
	run(["lfs", "pull"])
	var changed := _changed_between(before, run(["rev-parse", "HEAD"]).out)
	var note := "" if b.code != 0 else "\n(Your version before the merge is saved on the server as " + backup + ".)"
	if push_after:
		var u := run(["push"])
		trace += "$ git push\n" + u.out + "\n"
		if u.code != 0:
			var f := _fail(trace, u.out, "Merged, but sending failed. Press Push again.")
			f.changed_files = changed
			return f
		return {"ok": true, "log": trace, "changed_files": changed, "message": "Merged and sent!" + note}
	return {"ok": true, "log": trace, "changed_files": changed, "message": "Merged. Press Push to send it." + note}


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
	if p.get("conflict", false):
		p.log = trace
		p.push_after = true
		return p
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
