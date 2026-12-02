class_name EventChallenge
extends RefCounted

const DAILY_COURSES := ["harbor_sprint", "dock_dash", "tunnel_dash", "quay_loop",
	"dock_loop", "salt_speed", "salt_drag", "pine_delivery", "switchback_descent"]
const RUSH_COURSES := ["tunnel_dash", "salt_speed", "pine_delivery"]

var id: String
var title: String
var legs: Array[String] = []
var leg := 0
var medals := 0
var last_medal := 0


static func daily(day: int) -> EventChallenge:
	var challenge := EventChallenge.new()
	challenge.id = "daily_%d" % day
	challenge.title = "Daily Challenge"
	# A fixed list gives a predictable rotation across installs and time zones.
	challenge.legs.append(DAILY_COURSES[posmod(day, DAILY_COURSES.size())])
	return challenge


static func rush() -> EventChallenge:
	var challenge := EventChallenge.new()
	challenge.id = "redline_rush"
	challenge.title = "Redline Rush"
	challenge.legs.assign(RUSH_COURSES)
	return challenge


func has_next() -> bool:
	return last_medal > 0 and leg + 1 < legs.size()


func score(medal: String) -> void:
	last_medal = ["Finished", "Bronze", "Silver", "Gold"].find(medal)
	medals += maxi(last_medal, 0)


func complete() -> bool:
	return last_medal > 0 and leg + 1 == legs.size()


func reward_medal() -> String:
	var average := floori(float(medals) / legs.size())
	return ["Finished", "Bronze", "Silver", "Gold"][average]
