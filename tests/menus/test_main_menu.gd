extends TestCase
## The main menu: where its buttons lead, and what it does when one
## cannot lead anywhere.

const MAIN_MENU := preload("res://magiteknician/menus/main_menu.tscn")


func before_each() -> void:
	forget_progress()


func after_each() -> void:
	forget_progress()


func _menu() -> Node:
	return add_managed(MAIN_MENU.instantiate())


func test_a_button_pressed_while_the_menu_fades_out_changes_nothing() -> void:
	var menu := _menu()
	menu._on_practice_pressed()
	assert_true(menu.is_leaving())
	# A button that was clicked keeps the focus, and Space or Enter presses
	# it again, or another, while the menu fades out.
	menu._on_practice_pressed()
	menu._on_versus_pressed()
	menu._on_quit_pressed()
	assert_eq(menu.btn_pressed, menu.MenuItem.PRACTICE, "the first button pressed is where the menu goes")
	# Stop it there.
	menu.btn_pressed = menu.MenuItem.NONE


func test_starting_over_is_not_asked_while_the_menu_fades_out() -> void:
	Session.new_game()
	var menu := _menu()
	menu._on_replays_pressed()
	menu._on_new_game_pressed()
	assert_false(menu.get_node("StartOver").visible)
	assert_eq(menu.btn_pressed, menu.MenuItem.REPLAYS)
	menu.btn_pressed = menu.MenuItem.NONE


func test_continue_stays_in_the_menu_when_the_save_has_gone() -> void:
	Session.new_game()
	var menu := _menu()
	var continue_button: Button = menu.get_node("ButtonManager/Continue")
	assert_false(continue_button.disabled)
	# The save goes while the menu is open.
	forget_progress()
	menu._on_continue_pressed()
	menu._on_fade_transition_timeout()
	assert_eq(menu.btn_pressed, menu.MenuItem.NONE, "the menu can be used again")
	assert_true(continue_button.disabled, "and there is nothing to continue")
	assert_true(menu.get_node("FadeTransition").visible, "and it fades back in")
	menu._on_practice_pressed()
	assert_eq(menu.btn_pressed, menu.MenuItem.PRACTICE)
	menu.btn_pressed = menu.MenuItem.NONE


func test_a_save_that_cannot_be_read_is_not_lost_to_a_new_game() -> void:
	allow_errors = true
	var text := '{"campaign_id": "%s", "stages_cleared": 6,' % [Session.campaign.id]
	var file := FileAccess.open(Session.save_path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	var menu := _menu()
	assert_true(menu.get_node("ButtonManager/Continue").disabled, "it cannot be continued")
	Session.new_game()
	assert_eq(FileAccess.get_file_as_string(Session.save_path + KeptFile.UNREADABLE), text, "it was put aside, to be mended, and not written over")


func test_every_button_says_what_it_does_on_one_line() -> void:
	var menu := _menu()
	for button: Button in menu.get_node("ButtonManager").get_children():
		assert_false("\n" in button.text, String(button.name))
	assert_eq(menu.get_node("ButtonManager/Options").text, "Options")
