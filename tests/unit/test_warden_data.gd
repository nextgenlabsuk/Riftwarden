extends TestCase
## Validates the real game data files.

const EXPECTED: Array[StringName] = [&"pyra", &"glacien", &"volt", &"thorn", &"aegis", &"solara"]


func test_registry_has_six_unique_valid_wardens() -> void:
	var registry := Fixtures.registry()
	assert_eq(registry.wardens.size(), 6)
	var ids := {}
	for warden in registry.wardens:
		assert_not_null(warden)
		if warden == null:
			continue
		assert_eq(warden.validate(), PackedStringArray(), "%s is valid" % warden.id)
		ids[warden.id] = true
	for id in EXPECTED:
		assert_true(ids.has(id), "registry contains %s" % id)


func test_each_view_scene_instantiates_as_warden_view() -> void:
	for warden in Fixtures.registry().wardens:
		var view := warden.view_scene.instantiate()
		assert_true(view is WardenView, "%s view is a WardenView" % warden.id)
		assert_not_null(view.get_node_or_null("Model"), "%s has a Model node" % warden.id)
		view.free()


func test_wardens_are_not_recolours_of_each_other() -> void:
	# Each placeholder silhouette is built from a different set of parts.
	var signatures := {}
	for warden in Fixtures.registry().wardens:
		var view := warden.view_scene.instantiate()
		var parts := PackedStringArray()
		for child in view.get_node("Model").get_children():
			var mesh := (child as MeshInstance3D).mesh
			parts.append("%s@%s" % [mesh.get_class(), (child as Node3D).position.snappedf(0.1)])
		view.free()
		var signature := ",".join(parts)
		assert_false(signatures.has(signature), "%s silhouette differs" % warden.id)
		signatures[signature] = true


func test_starter_deck_is_valid() -> void:
	var deck := Fixtures.deck()
	assert_eq(deck.validate(), PackedStringArray())
	assert_eq(deck.wardens.size(), DeckDefinition.STANDARD_SIZE)


func test_battle_config_values_are_sane() -> void:
	var config := Fixtures.config()
	assert_true(config.energy_cap >= config.starting_energy)
	assert_true(config.rift_core_max_health > 0)
	var cheapest := 9999
	for warden in Fixtures.deck().wardens:
		cheapest = mini(cheapest, warden.summon_cost)
	assert_true(config.starting_energy >= cheapest, "player can summon at least one Warden")
