class_name WorldCache
extends RefCounted
## 지역을 만들 때 오래 걸리는 계산 결과(지형 격자, 나무·바위 자리)를 사용자 폴더에 압축해 남겨 두고
## 다음 실행부터 그대로 읽는다. 같은 지역을 이 실행 안에서 다시 만들 때는 메모리에 둔 것을 쓴다.
## 키에는 게임 버전과 계산에 쓰인 스크립트의 수정 시각, 배치 상수가 들어가므로 규칙을 바꾸면 저절로 새로 계산한다.
## 캐시가 없거나 읽을 수 없으면 그냥 다시 계산하면 된다(게임 진행에는 영향이 없다).

const DIR := "user://world_cache"
## 계산 방식을 바꿨는데 스크립트 수정 시각이 같을 때(배포 빌드) 올린다.
const FORMAT := 1

## 디스크 캐시를 쓸지(시험에서 끌 수 있다)
static var disk_enabled := true
static var _memory: Dictionary = {}


## 캐시 키: 버전·형식·스크립트 수정 시각·추가 값(배치 상수 등)의 해시
static func make_key(scripts: Array[String], extra: Variant) -> String:
	var parts: Array = [FORMAT, String(ProjectSettings.get_setting("application/config/version", "")), extra]
	for path in scripts:
		parts.append(FileAccess.get_modified_time(path) if FileAccess.file_exists(path) else 0)
	return "%x" % hash(var_to_str(parts))


## 이름·키로 찾는다. 없으면 빈 사전.
static func load_data(cache_name: String, key: String) -> Dictionary:
	var mem_key := cache_name + ":" + key
	if _memory.has(mem_key):
		return _memory[mem_key]
	if not disk_enabled:
		return {}
	var path := DIR.path_join("%s_%s.bin" % [cache_name, key])
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return {}
	var data: Variant = f.get_var(false)
	f.close()
	if not (data is Dictionary):
		return {}
	_memory[mem_key] = data
	return data


## 남긴다(같은 이름의 예전 키 파일은 지운다).
static func save_data(cache_name: String, key: String, data: Dictionary) -> void:
	_memory[cache_name + ":" + key] = data
	if not disk_enabled:
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var dir := DirAccess.open(DIR)
	if dir:
		for file in dir.get_files():
			if file.begins_with(cache_name + "_") and file != "%s_%s.bin" % [cache_name, key]:
				dir.remove(file)
	var path := DIR.path_join("%s_%s.bin" % [cache_name, key])
	var f := FileAccess.open_compressed(path + ".tmp", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return
	f.store_var(data, false)
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path))


## 메모리에 둔 것만 비운다(디스크 파일은 남는다).
static func clear_memory() -> void:
	_memory.clear()
