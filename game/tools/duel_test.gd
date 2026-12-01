extends Node
var m
func _ready() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://ltkd3d_save.json"))
	m = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	await get_tree().create_timer(0.3).timeout
	GS.new_game("QA", "nu")
	m.ui.close(); m.start()
	m.modes.start_duel({})
	await get_tree().create_timer(5.0).timeout
	print("[duel] paused=", m.paused, " mode=", m.mode, " active=", m.modes.active, " cd=", m.modes.countdown, " enemies=", m.enemies.size(), " allies=", m.allies.size())
	for e in m.enemies: print("[duel] dealt ", m.combat.damage(m.allies[0] if m.allies.size() else m.hero, e, 999999.0), " dead=", e.dead, " inv=", e.invuln)
	await get_tree().create_timer(2.0).timeout
	print("[duel] after active=", m.modes.active, " wins=", GS.s.wins, " rating=", GS.s.rating)
	get_tree().quit()
