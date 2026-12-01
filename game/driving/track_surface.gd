class_name TrackSurface
extends RefCounted

const GRIP := {
	"asphalt": 1.0, "wet_asphalt": 0.79, "concrete": 1.04, "gravel": 0.71,
	"dirt": 0.64, "mud": 0.49, "snow": 0.46, "ice": 0.24, "grass": 0.54,
	"sand": 0.42,
}

const DRAG := {
	"asphalt": 0.014, "wet_asphalt": 0.016, "concrete": 0.015, "gravel": 0.046,
	"dirt": 0.058, "mud": 0.10, "snow": 0.064, "ice": 0.013, "grass": 0.047,
	"sand": 0.11,
}
