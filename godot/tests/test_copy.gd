extends TestCase

func test_every_row_has_flavor() -> void:
	for table: String in ["weapons", "perks", "glowups", "mods", "schools", "spells", "cards", "powerups", "zombies"]:
		for id: String in Data.t(table):
			if not id.begins_with("_"):
				ok(str(Data.row(table, id).get("flavor", "")) != "", "%s %s has flavour" % [table, id])
	for school: String in Data.t("schools"):
		for up: String in Data.row("schools", school)["ups"]:
			ok(str(Data.row("schools", school)["ups"][up].get("flavor", "")) != "", "%s %s has flavour" % [school, up])

	for up: String in Data.t("blip")["tree"]:
		ok(str(Data.t("blip")["tree"][up].get("flavor", "")) != "", "blip %s has flavour" % up)

func test_the_idiot_opens_with_his_line() -> void:
	ok(str(Data.strings["dummy_say"][0]).contains("geode maxxing"), "the running joke stays first")
	ok((Data.strings["loading_tip"] as Array).size() >= 50, "loading tips")
