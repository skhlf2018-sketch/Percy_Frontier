class_name SaveSystem
extends RefCounted
## 저장 파일(기획서 §20.2): 자동 저장 1칸과 수동 저장 3칸. 파일은 JSON이고 버전 정보를 남긴다.
## 덮어쓰기 전의 파일은 .bak으로 남겨, 저장 도중 문제가 생겨도 직전 상태로 되돌릴 수 있다.
## 게임 속 상태를 모으고 되돌리는 일은 Game이 맡고, 여기서는 파일 읽기·쓰기만 한다.

const VERSION := 1
const DIR := "user://saves"
const AUTO := "auto"
const MANUAL_SLOTS: Array[String] = ["1", "2", "3"]

static var directory := DIR
## 이 게임(캐릭터)이 불러오거나 저장한 칸(세비 「쫓기던 중」 표시를 적을 칸, Game이 시작할 때 다시 정한다)
static var used_slots: Array[String] = []
## 세비에서 쫓기는 중인지(켜져 있는 동안 저장하는 칸에도 표시를 남긴다)
static var pursuit_active: bool = false


static func all_slots() -> Array[String]:
	var out: Array[String] = [AUTO]
	out.append_array(MANUAL_SLOTS)
	return out


static func slot_label(slot: String) -> String:
	return "자동 저장" if slot == AUTO else "수동 저장 %s" % slot


static func path_for(slot: String) -> String:
	return directory.path_join("%s.json" % slot)


## 저장한다. 성공하면 OK.
static func write(slot: String, game_data: Dictionary, summary: Dictionary) -> Error:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory) if directory.begins_with("user://") else directory)
	var path := path_for(slot)
	var doc := {
		"version": VERSION,
		"saved_at": int(Time.get_unix_time_from_system()),
		"summary": summary,
		"game": game_data,
	}
	var text := JSON.stringify(doc, "\t")
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(text)
	f.close()
	# 이전 파일은 백업으로 남기고, 새 파일을 제자리에 옮긴다.
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(path, path + ".bak")
	var err := DirAccess.rename_absolute(tmp, path)
	if not used_slots.has(slot):
		used_slots.append(slot)
	_write_pursuit(slot, pursuit_active)
	return err


## 읽는다. 파일이 없거나 깨졌으면 백업을 시도하고, 그래도 안 되면 빈 사전.
static func read(slot: String) -> Dictionary:
	var doc := _read_file(path_for(slot))
	if doc.is_empty():
		doc = _read_file(path_for(slot) + ".bak")
	if not doc.is_empty():
		doc["slot"] = slot
		if FileAccess.file_exists(pursuit_path(slot)):
			doc["pursuit"] = true
	return doc


static func _read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var text := FileAccess.get_file_as_string(path)
	# 깨진 파일은 조용히 건너뛰고 백업을 읽는다(JSON.parse_string은 엔진 오류를 남긴다).
	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		return {}
	var doc: Dictionary = json.data
	if not doc.has("game") or int(doc.get("version", 0)) <= 0:
		return {}
	if int(doc.version) > VERSION:
		push_warning("더 새로운 버전의 저장 파일입니다: %s" % path)
	return doc


static func exists(slot: String) -> bool:
	return FileAccess.file_exists(path_for(slot)) or FileAccess.file_exists(path_for(slot) + ".bak")


## 가장 최근에 저장한 칸(없으면 빈 문자열)
static func latest_slot() -> String:
	var best := ""
	var best_time := -1
	for slot in all_slots():
		var doc := read(slot)
		if doc.is_empty():
			continue
		var t := int(doc.get("saved_at", 0))
		if t > best_time:
			best_time = t
			best = slot
	return best


static func delete(slot: String) -> void:
	for p in [path_for(slot), path_for(slot) + ".bak", pursuit_path(slot)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


## 저장 문서 안의 성장 기록(game.state.progress, GameState.to_dict가 남긴 것). 없으면 빈 사전.
static func progress_of(doc: Dictionary) -> Dictionary:
	var game: Variant = doc.get("game", {})
	var state: Variant = (game as Dictionary).get("state", {}) if game is Dictionary else {}
	var pr: Variant = (state as Dictionary).get("progress", {}) if state is Dictionary else {}
	return pr if pr is Dictionary else {}


## 목록 표시용 한 줄 설명
static func describe(doc: Dictionary) -> String:
	if doc.is_empty():
		return "비어 있음"
	var s: Dictionary = doc.get("summary", {})
	var when := Time.get_datetime_string_from_unix_time(int(doc.get("saved_at", 0)) + _tz_offset(), true)
	var play := int(s.get("play_time", 0))
	# 예전 레벨 곡선(최고 Lv 30)의 저장은 불러올 때 레벨을 옮기므로(PlayerProgress), 목록에도 옮긴 레벨을 보인다.
	var lv := int(s.get("level", 1))
	var pr := progress_of(doc)
	if PlayerProgress.is_legacy(pr):
		lv = PlayerProgress.migrated_level_of(pr)
	return "%s · Lv %d · %s · 게임 속 %s · 플레이 %d:%02d · %s" % [
		s.get("name", "?"), lv, s.get("area", ""), s.get("clock", ""),
		play / 3600, (play / 60) % 60, when]


static func _tz_offset() -> int:
	var tz := Time.get_time_zone_from_system()
	return int(tz.get("bias", 0)) * 60


# --- 세비(7지역 감옥) 「쫓기던 중에 껐다」 표시 ---
# 사장님 결정: 들키기 직전·경보 중·쫓기는 중에 게임을 끄면, 불러온 직후 5초 보호 없이 그대로 이어서 쫓긴다.
# 전투 중에는 저장이 막혀 마지막 저장은 쫓기기 전 것이므로, 저장 파일은 건드리지 않고 옆에 작은 표시 파일(<칸>.pursuit)만
# 바로 적고 지운다(창 닫기·강제 종료에도 남는다). 표시는 이 캐릭터가 쓴 칸(used_slots)과, 같은 캐릭터의 자동 저장 칸에 적는다.

static func pursuit_path(slot: String) -> String:
	return directory.path_join("%s.pursuit" % slot)


## 쫓기는 중이 되면 표시를 적고, 풀리면 지운다. character: 지금 캐릭터 이름(자동 저장 칸이 같은 캐릭터인지 볼 때)
static func set_pursuit(on: bool, character: String = "") -> void:
	pursuit_active = on
	var slots: Array[String] = used_slots.duplicate()
	if not slots.has(AUTO) and not slots.is_empty():
		var auto := _read_file(path_for(AUTO))
		var auto_name := String((auto.get("summary", {}) as Dictionary).get("name", "")) if not auto.is_empty() else ""
		if auto_name != "" and auto_name == character:
			slots.append(AUTO)
	for slot in slots:
		if on and not FileAccess.file_exists(path_for(slot)):
			continue
		_write_pursuit(slot, on)


static func has_pursuit(slot: String) -> bool:
	return FileAccess.file_exists(pursuit_path(slot))


static func _write_pursuit(slot: String, on: bool) -> void:
	var p := pursuit_path(slot)
	if on:
		var f := FileAccess.open(p, FileAccess.WRITE)
		if f:
			f.store_string("{\"saved_at\": %d}" % int(Time.get_unix_time_from_system()))
			f.close()
	elif FileAccess.file_exists(p):
		DirAccess.remove_absolute(p)
