class_name FootballModeMenu
extends VersusModeMenu
## Each format has its own level selector. Online availability never locks solo play.

signal first_shot_chosen
signal practice_chosen

enum Page { FORMATS, DUEL, TEAM, INVITE, GUIDE }

const CPU_LINES := {
	&"easy": "Máy áp sát chậm, thường sút gần",
	&"normal": "Máy tăng tốc khi đuổi bóng, biết chọn góc sút",
	&"hard": "Máy áp sát nhanh, sút xa và phòng ngự chặt",
}
const CPU_BUTTONS := {&"easy": ^"%FivesEasy", &"normal": ^"%FivesNormal", &"hard": ^"%FivesHard"}

var page := Page.FORMATS
var fives_level := &"easy"


func _ready() -> void:
	super()
	$InviteCard.bind_compose(TouchUi.ensure_compose_bar(self))
	%Duel.pressed.connect(show_page.bind(Page.DUEL))
	%Team.pressed.connect(show_page.bind(Page.TEAM))
	%FirstShot.pressed.connect(first_shot_chosen.emit)
	%Fives.pressed.connect(mode_chosen.emit.bind(FivesRules.MODE))
	%Invite.pressed.connect(show_page.bind(Page.INVITE))
	%GotIt.pressed.connect(back_requested.emit)
	%Learn.pressed.connect(practice_chosen.emit)
	%TeamHelp.pressed.connect(show_page.bind(Page.GUIDE))
	$TeamGuide.back_requested.connect(show_page.bind(Page.TEAM))
	%Solo.pressed.connect(mode_chosen.emit.bind(FivesRules.SOLO))
	%Coop.pressed.connect(func() -> void: mode_chosen.emit(FivesRules.COOP.find_key(fives_level)))
	var group := ButtonGroup.new()
	for level_id: StringName in CPU_BUTTONS:
		var button := get_node(CPU_BUTTONS[level_id]) as Button
		button.button_group = group
		button.pressed.connect(pick_fives_level.bind(level_id))
	pick_fives_level(fives_level)


func show_page(next: Page) -> void:
	var previous := page
	page = next
	$Formats.visible = page == Page.FORMATS
	$Cards.visible = page == Page.DUEL
	$FivesCards.visible = page == Page.TEAM
	$InviteCard.visible = page == Page.INVITE
	$TeamGuide.visible = page == Page.GUIDE
	$TitleFrame.visible = page != Page.GUIDE
	$BackPanel.visible = page != Page.GUIDE
	match page:
		Page.FORMATS:
			_show_previews()
			$TitleFrame/Heading.text = "Sân bóng đá"
			if previous == Page.TEAM:
				%Team.grab_focus()
				return
		Page.DUEL:
			$TitleFrame/Heading.text = "Bóng đá đầu to"
		Page.TEAM:
			$TitleFrame/Heading.text = "Sân 5"
			if previous == Page.INVITE or previous == Page.GUIDE:
				var source := %Invite as Button if previous == Page.INVITE else %TeamHelp as Button
				source.grab_focus()
				return
		Page.INVITE:
			$TitleFrame/Heading.text = "Phòng Sân 5"
	focus_default()


func focus_default() -> void:
	match page:
		Page.FORMATS:
			%Duel.grab_focus()
		Page.DUEL:
			super()
		Page.TEAM:
			%Solo.grab_focus()
		Page.INVITE:
			$InviteCard.focus_default()
		Page.GUIDE:
			get_viewport().gui_release_focus()


func pick_fives_level(level_id: StringName) -> void:
	fives_level = level_id
	(get_node(CPU_BUTTONS[level_id]) as Button).button_pressed = true
	%CpuHint.text = CPU_LINES[level_id]
	%Solo.text = "1 người đấu máy · %s" % MatchEntry.LEVEL_NAMES[level_id]
	%Coop.text = "2 người đấu máy · %s" % MatchEntry.LEVEL_NAMES[level_id]


func set_online_enabled(on: bool, others: int = 0, matches: bool = false) -> void:
	super(on, others, matches)
	%Matches.visible = true
	%Matches.disabled = not on or not matches
	%Fives.disabled = not on
	%Coop.disabled = not on
	%Coop.tooltip_text = "Người mở trận chọn độ khó cho cả hai" if on else "Vào cùng phòng với một người bạn"
	%FivesHint.text = "Mỗi đội hai người · Cùng tới sân để bắt đầu" if on else "Vào cùng phòng với ba người bạn"


func set_touch_enabled(on: bool) -> void:
	super(on)
	$FivesCards.theme_type_variation = $Cards.theme_type_variation
	($TeamGuide as VersusHowTo).set_touch_enabled(on)
	$InviteCard.set_touch_enabled(on)
	%GuideHint.text = "Dùng cần gạt, chuyền, sút và đổi cầu thủ" if on else "Phím di chuyển, chuyền, sút và đổi cầu thủ"
	for button: Button in [%Fives, %Invite, %TeamHelp, %Learn, %Solo, %Coop, %FivesEasy, %FivesNormal, %FivesHard]:
		TouchUi.apply_min_height(button, on)


## Set up only when the choice is visible. Reuse the same stills on back.
func _show_previews() -> void:
	if $Formats/Duel/Preview.get_child_count() > 0:
		return
	var duel := FootballPitchView.new()
	duel.standalone = true
	duel.position = Vector2(-17, -29)
	duel.scale = Vector2(0.5, 0.5)
	$Formats/Duel/Preview.add_child(duel)
	duel.show_preview()
	var team := FivesPitch.new()
	team.position = Vector2(-17, -21)
	team.scale = Vector2(0.5, 0.5)
	$Formats/Team/Preview.add_child(team)
	for i in team.runners.size():
		var runner := team.runners[i]
		var side := FivesRules.team(i)
		runner.show_runner(FivesPitch.ORIGIN + FivesRules.home(i), 1 - 2 * side, false, 0, false)
		runner.scale *= 1.5
