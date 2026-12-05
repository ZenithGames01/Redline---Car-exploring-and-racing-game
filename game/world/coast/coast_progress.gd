class_name CoastProgress
extends RefCounted

const SAVE_PATH := "user://cinder_coast.json"
const DEFAULT_SITE := "harbor"
const CITY_GARAGES := ["quarter_garage", "meridian_garage", "lantern_garage"]

var visited: Dictionary[String, bool] = {}
var discovered: Dictionary[String, bool] = {DEFAULT_SITE: true}


func load_from(path: String = SAVE_PATH) -> void:
	if not FileAccess.file_exists(path):
		return
	var payload: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not payload is Dictionary or payload.get("version") != 1:
		return
	var found: Variant = payload.get("sites", [])
	if found is Array:
		for site: Dictionary in CoastRoute.SITES:
			var id: String = site["id"]
			if id in found:
				discovered[id] = true
		for garage: String in CITY_GARAGES:
			if garage in found:
				discovered[garage] = true
	var explored: Variant = payload.get("cells", [])
	if explored is Array:
		for key: Variant in explored.slice(0, 16384):
			if key is String and key.length() <= 12:
				visited[key] = true


func save_to(path: String = SAVE_PATH) -> Error:
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify({
		"version": 1, "sites": discovered.keys(), "cells": visited.keys(),
	}))
	var status := file.get_error()
	file.close()
	if status != OK:
		return status
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),
		ProjectSettings.globalize_path(path))


func explore(at: Vector3) -> bool:
	var key := CoastRoute.cell_id(CoastRoute.cell(at))
	if visited.has(key):
		return false
	visited[key] = true
	return true
