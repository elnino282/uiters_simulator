class_name WardrobeWiring
extends RefCounted
## The wardrobe, player look, profile saving and milestone rewards in the shell (G5b, G12b, G12d): keeps the account's
## look JSON across levels, applies earned items and opens "Thẻ SV & Tủ đồ" or the character creator as needed.

var net: NetClient
var gameplay: GameplayRoot
var wardrobe: WardrobeScreen
var character: CharacterScreen
var game_menu: GameMenu
var toast: Toast
var reward_dialog: RewardDialog
var celebration: Celebration
var online: OnlineScreensWiring
var drl: DrlWiring
var daily: DailyWiring
var settings_path: String
var refresh_hud: Callable
var open_wardrobe_tab: Callable

## The account's look (AvatarLook JSON), drawn on the local player; kept for the next level.
var avatar_json: String = ""
## The account's major, sent again with the display name when the wardrobe saves the look.
var major: String = ""
## The wardrobe sent a look to the server and waits for its answer (it saves when it closes, G12d).
var _saving_look := false
## Milestone rewards waiting until the player is free to see them (not in a minigame or a menu).
var _pending_rewards: Array[Dictionary] = []
## What a quest just gave (the student card, the polo and the cap, ONB-03): the reward box with Mặc ngay shows them.
var _pending_wear: Array[ItemDefinition] = []
## Mặc ngay sent a look to the server and waits for its answer.
var _wearing := false
var _just_graduated := false


func _init(client: NetClient, gameplay_root: GameplayRoot, wardrobe_ui: WardrobeScreen,
		character_ui: CharacterScreen, menu_ui: GameMenu, hud_toast: Toast,
		rewards_ui: RewardDialog, celebration_ui: Celebration, online_wiring: OnlineScreensWiring,
		local_settings_path: String) -> void:
	net = client
	gameplay = gameplay_root
	wardrobe = wardrobe_ui
	character = character_ui
	game_menu = menu_ui
	toast = hud_toast
	reward_dialog = rewards_ui
	celebration = celebration_ui
	online = online_wiring
	settings_path = local_settings_path
	character.profile_submitted.connect(net.save_profile)
	net.profile_saved.connect(_on_profile_saved)
	net.profile_refused.connect(_on_profile_refused)
	net.progress_received.connect(_on_progress_received)
	wardrobe.settings_path = settings_path
	wardrobe.closed.connect(_on_wardrobe_closed)
	wardrobe.look_saved.connect(_on_wardrobe_saved)
	gameplay.inventory.item_added.connect(_on_item_added)
	if reward_dialog != null:
		reward_dialog.closed.connect(func() -> void:
			gameplay.modes.release(ModeController.Mode.MENU)
			if refresh_hud.is_valid():
				refresh_hud.call())
		reward_dialog.wardrobe_requested.connect(func() -> void:
			gameplay.modes.release(ModeController.Mode.MENU)
			if open_wardrobe_tab.is_valid():
				open_wardrobe_tab.call())
		reward_dialog.wear_requested.connect(wear)


func bind_progression(drl_wiring: DrlWiring, daily_wiring: DailyWiring) -> void:
	drl = drl_wiring
	daily = daily_wiring
	if drl != null:
		drl.changed.connect(refresh)
		drl.reward_received.connect(func(reward: Dictionary) -> void:
			_just_graduated = _just_graduated or bool(reward.graduated)
			_pending_rewards.append(reward)
			show_rewards())
		drl.event_items_received.connect(notify_items)
	if daily != null:
		daily.changed.connect(refresh)


## Applies the account's saved look on login, or returns true after opening the character creator when empty (G4).
func bind_character_login(display_name: String, account_major: String, account_avatar_json: String) -> bool:
	major = account_major
	if account_avatar_json.is_empty():
		character.open(display_name, StringName(account_major))
		return true
	avatar_json = account_avatar_json
	apply_look()
	return false


func close_screens() -> void:
	character.close()
	wardrobe.close()


## The graduation banner for a graduation line; any other announcement stays a toast and a chat line.
func celebrate_announcement(text: String, here: bool) -> void:
	if celebration != null and ChatRules.is_graduation_line(text):
		celebration.celebrate(text, here, _just_graduated)
		_just_graduated = false


## A minigame or a seasonal event gave items (the headband, the headphones, the Santa hat): one toast each.
func notify_items(ids: Array[StringName]) -> void:
	for id in ids:
		toast.show_message(Toast.ITEM_FORMAT % gameplay.inventory.definition(id).display_name)


func flush_rewards_if_free(free: bool) -> void:
	if free and not (_pending_rewards.is_empty() and _pending_wear.is_empty()):
		show_rewards.call_deferred()


## I while exploring: the wardrobe with the player's look, card details and owned items.
func open() -> void:
	if gameplay.player == null or not gameplay.modes.is_exploring() or not gameplay.modes.request(ModeController.Mode.MENU):
		return
	var name := online.display_name if not online.display_name.is_empty() else LocalSettings.new(settings_path).display_name()
	wardrobe.settings_path = settings_path
	wardrobe.items = gameplay.inventory.definitions()
	wardrobe.show_drl(drl.state if drl != null else {}, daily.title if daily != null else "")
	wardrobe.open(gameplay.player.paperdoll().look, name, StringName(major), gameplay.state.has_student_card, _owned_items())
	if refresh_hud.is_valid():
		refresh_hud.call()


## What the player's student card says (StudentCard.show_card): the MSSV and the cohort come from the server, so offline
## they are empty.
func card_data() -> Dictionary:
	var state: Dictionary = drl.state if drl != null else {}
	return {"name": online.display_name if not online.display_name.is_empty() else LocalSettings.new(settings_path).display_name(),
			"major": wardrobe.majors.name_of(StringName(major)), "mssv": str(state.get("mssv", "")), "cohort": int(state.get("cohort", 0))}


## The wardrobe's data that changes while it is closed: the ĐRL, the title, the items owned (the red dots, G12d).
func refresh() -> void:
	wardrobe.show_drl(drl.state if drl != null else {}, daily.title if daily != null else "")
	wardrobe.items = gameplay.inventory.definitions()
	wardrobe.set_owned(_owned_items())
	game_menu.set_tab_dot(GameMenu.Tab.WARDROBE, wardrobe.has_new())


func apply_look() -> void:
	if gameplay.player != null and not avatar_json.is_empty():
		var doll := gameplay.player.paperdoll()
		doll.apply(AvatarLook.from_json(avatar_json, doll.catalog))


## Shows the waiting rewards once the player explores (G12b): the box holds the game while it is open.
func show_rewards() -> void:
	if reward_dialog == null or (_pending_rewards.is_empty() and _pending_wear.is_empty()) or reward_dialog.visible \
			or not gameplay.modes.is_exploring():
		return
	if not gameplay.modes.request(ModeController.Mode.MENU):
		return
	if not _pending_wear.is_empty():
		reward_dialog.add_reward(_pending_wear.duplicate(), 0, 0, true)
		_pending_wear.clear()
	for reward in _pending_rewards:
		var items: Array[ItemDefinition] = []
		for item_id: String in reward.items:
			var item := gameplay.inventory.definition(StringName(item_id))
			if item != null:
				items.append(item)
		reward_dialog.add_reward(items, int(reward.badge), int(reward.milestone))
	_pending_rewards.clear()
	if not reward_dialog.visible:
		gameplay.modes.release(ModeController.Mode.MENU)


## Mặc ngay in the reward box: the items go on the player (an optional kind like the cap too). Online the server checks
## and stores the look first, as for the wardrobe.
func wear(items: Array[ItemDefinition]) -> void:
	if gameplay.player == null:
		return
	var doll := gameplay.player.paperdoll()
	var look := doll.look.duplicate_look() if avatar_json.is_empty() else AvatarLook.from_json(avatar_json, doll.catalog)
	# When two rewards share a slot, wear the first one shown in the box.
	for kind: StringName in AvatarCatalog.KINDS:
		for item in items:
			if item.wearable and not item.avatar_option.is_empty() and doll.catalog.find(kind, item.avatar_option) != null:
				look.set_id(kind, item.avatar_option)
				break
	var new_json := look.to_json()
	if new_json == avatar_json:
		return
	if net.is_online():
		_wearing = true
		net.save_profile(online.display_name, StringName(major), new_json)
		return
	avatar_json = new_json
	apply_look()


func _on_profile_saved(display_name: String, account_major: String, account_avatar_json: String) -> void:
	avatar_json = account_avatar_json
	online.display_name = display_name
	major = account_major
	apply_look()
	if _wearing:
		_wearing = false
		return
	if _saving_look or wardrobe.visible:
		_saving_look = false
		wardrobe.close()
		return
	character.close()
	# A new account goes straight into the shared room (ONB-02).
	online.enter_first_room(display_name)


func _on_profile_refused(reason: LoginRules.Refusal) -> void:
	var text := LoginRules.refusal_text(reason)
	if reason == LoginRules.Refusal.BAD_NAME:
		# A name of the right form was refused for a blocked word or for posing as Hệ thống (RoomRules.is_allowed_name).
		# Mặc ngay and the wardrobe send the account's name; the character screen sends the typed one.
		var sent_name := online.display_name if _wearing or _saving_look or wardrobe.visible else character.typed_name()
		text = RoomRules.name_refusal_text(sent_name)
	# The wardrobe saves when it closes (G12d), Mặc ngay at once: a refused look is told in a notice.
	if _wearing:
		_wearing = false
		toast.show_message(text)
		return
	if _saving_look:
		_saving_look = false
		wardrobe.show_refusal(text)
		toast.show_message(text)
		return
	if wardrobe.visible:
		wardrobe.show_refusal(text)
	else:
		character.show_refusal(text)


## The server's progress (after login and after each reported event) and the look that goes with it.
func _on_progress_received(progress_json: String, account_avatar_json: String) -> void:
	gameplay.load_progress(progress_json)
	refresh.call_deferred()
	if not account_avatar_json.is_empty():
		avatar_json = account_avatar_json
		apply_look()


## The card brings the lanyard. Clothes go to the wardrobe and the reward box offers Mặc ngay (GDD §2a).
func _on_item_added(item_id: StringName) -> void:
	if gameplay.player == null:
		return
	var doll := gameplay.player.paperdoll()
	var look := doll.look.duplicate_look() if avatar_json.is_empty() else AvatarLook.from_json(avatar_json, doll.catalog)
	if look.receive_item(item_id):
		avatar_json = look.to_json()
		apply_look()
	var item := gameplay.inventory.definition(item_id)
	if item != null and item.icon != null and gameplay.modes.current() != ModeController.Mode.MINIGAME:
		doll.celebrate_item(item.icon)
	if item != null and (item.wearable or item_id == GameState.STUDENT_CARD) and reward_dialog != null:
		_pending_wear.append(item)
		show_rewards.call_deferred()


func _owned_items() -> Array[ItemDefinition]:
	var owned: Array[ItemDefinition] = []
	for item_id in gameplay.state.items:
		var item := gameplay.inventory.definition(item_id)
		if item != null:
			owned.append(item)
	return owned


func _on_wardrobe_closed() -> void:
	game_menu.set_tab_dot(GameMenu.Tab.WARDROBE, wardrobe.has_new())
	gameplay.modes.release(ModeController.Mode.MENU)
	if refresh_hud.is_valid():
		refresh_hud.call()


## Online the server checks and stores the look (profile_saved closes the wardrobe); offline it applies at once.
func _on_wardrobe_saved(new_avatar_json: String) -> void:
	if net.is_online():
		_saving_look = true
		net.save_profile(online.display_name, StringName(major), new_avatar_json)
		return
	avatar_json = new_avatar_json
	apply_look()
	wardrobe.close()
