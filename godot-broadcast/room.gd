extends Node3D

const OrbitWalk = preload("res://orbit_walk.gd")
const NativeCasinoAudio = preload("res://native_casino_audio.gd")
var native_audio: Node3D
const RecordingTelemetry = preload("res://recording_telemetry.gd")
var recording_telemetry: RefCounted
var recording_shot := "wide"
var recording_fresh := false
const VOTE_TABLES := {"slots":"ORBIT ARCADE", "blackjack":"BLACKJACK", "baccarat":"BACCARAT",
	"liars_dice":"LIAR’S DICE", "roulette":"ROULETTE", "craps":"CRAPS", "sic_bo":"SIC BO"}
const VenueLightBake = preload("res://venue_light_bake.gd")
const Curator = preload("res://venue_art_curator.gd")
const DealTimeline = preload("res://deal_timeline.gd")
const DEAL_ORIGIN := Vector3(0, 1.113, -1.065)
const Machined = preload("res://machined_shell.gd")
const Director = preload("res://camera_director.gd")
const TablePlayer = preload("res://table_player.gd")
const TableTalk = preload("res://table_talk.gd")
const ChipCues = preload("res://chip_cues.gd")
const LoungeCue = preload("res://lounge_cue.gd")
const RailService = preload("res://rail_service.gd")
const MiraBar = preload("res://mira_bar.gd")
const ChipSplash = preload("res://chip_splash.gd")
const TableShader = preload("res://projection_table.gdshader")
const RailShader = preload("res://projection_rail.gdshader")
const NightWindow = preload("res://night_window.gdshader")
const HoloCard = preload("res://holo_card.gdshader")
const ACTION_NAMES := {"check":"CHECKS", "fold":"FOLDS", "call":"CALLS", "bet":"BETS",
	"raise":"RAISES TO", "all_in":"ALL-IN TO", "small_blind":"SMALL BLIND", "big_blind":"BIG BLIND"}
const COOL_INK = Color("#a8f6ff")
const HOT_INK = Color("#ffd1f0")
# Original paths avoid platform color-emoji substitution for card suits.
const SUIT_PATHS := {
	"♠": "M50 8 C44 20 17 34 13 52 C7 73 32 85 46 67 C43 79 38 85 30 90 H70 C62 85 57 79 54 67 C68 85 93 73 87 52 C83 34 56 20 50 8 Z",
	"♥": "M50 89 C34 75 12 60 10 40 C7 18 33 5 50 26 C67 5 93 18 90 40 C88 60 66 75 50 89 Z",
	"♣": "M49 10 C68 9 77 29 65 44 C83 39 94 49 91 65 C88 80 68 84 55 70 C58 82 63 87 70 90 H30 C37 87 42 82 45 70 C32 84 12 80 9 65 C6 49 17 39 35 44 C23 29 31 10 49 10 Z",
	"♦": "M50 7 C61 25 75 40 91 50 C75 60 61 75 50 93 C39 75 25 60 9 50 C25 40 39 25 50 7 Z",
}
const CasinoFloor = preload("res://casino_floor.gd")
const LoungeZone = preload("res://lounge_zone.gd")
const SEATS = [Vector3(-2.12,0,1.68), Vector3(2.12,0,1.68), Vector3(-2.12,0,-1.68), Vector3(2.12,0,-1.68)]
const COLORS = [Color("#d79a6b"),Color("#69bfb3"),Color("#c27ca2"),Color("#829cce")]
const NAMES = ["ATLAS", "VEGA", "NOVA", "ECHO"]
var director := Director.new()
var cameras := {}
var cast_players: Array[TablePlayer] = []
var orbit_walk := OrbitWalk.new()
var orbit_home: Transform3D
var vega_walk := OrbitWalk.new()
var vega_home: Transform3D
var travel_paths: Array = []
var travel_homes: Array[Transform3D] = []
const TRAVEL_GAMES := ["slots","blackjack","baccarat","roulette"]
const TRAVEL_FLAGS := ["orbit_travel","blackjack_travel","baccarat_travel","roulette_travel"]
const TRAVEL_MS := [14000,14000,21000,24000]
var orbit_contact: MeshInstance3D
var orbit_walk_shot := false
var orbit_control_shot := false
var orbit_press_key := ""
var orbit_press_first := -1
const ORBIT_PRESS_MS := 2400
var side_hud_was_visible := false
var orbit_walk_first := -1
var orbit_walk_key := ""
var pose_elapsed := 0.0
var talk := TableTalk.new()
var chip_cues := ChipCues.new()
var seen_transfer := -1
var splash: ChipSplash
var splash_preview := -1
var splash_actor := -1
var splash_street := ""
var preview_elapsed := 0.0
var chip_positions: Array[Vector3] = []
var captions: PanelContainer
var caption_name: Label
var caption_line: Label
var captions_enabled := true
var caption_signature := ""
var deal := DealTimeline.new()
var dealer_head: Node3D
var dealer_arm: Node3D
var deals_enabled := true
var board: Array[Label3D] = []
var pockets := []
var stacks: Array[MultiMesh] = []
var cool_face: ShaderMaterial
var hot_face: ShaderMaterial
var back_material: ShaderMaterial
var card_plane: PlaneMesh
var table_surface: ShaderMaterial
var table_actor := -1
var suit_textures := {}
var lounge := LoungeCue.new()
var mira: MiraBar
var rail_service: RailService
var lounge_panel: PanelContainer
var lounge_drink: Label
var lounge_stats: Label
var lounge_audit := false
var lounge_zone: Node3D
var curator: Node3D
var casino_floor: Node3D
var state := {}
var feed_ms := -10000
var live := false
var score_line: Label
var shot_line: Label
var action_line: Label
var action_copy := ""
var action_at := -10000
var action_actor := -1
var action_street := ""
var chip_copy := ""
var action_audit := ""
var score_signature := ""
var http: HTTPRequest
var capturing := false
var audit_feed := false
var audit_signature := ""

func _ready() -> void:
	cool_face = _card_material(Color("#27dcff"), Color("#08273e"))
	hot_face = _card_material(Color("#ff54b8"), Color("#39132d"))
	back_material = _card_material(Color("#8368c5"), Color("#1a1735"), true)
	card_plane = PlaneMesh.new()
	card_plane.size = Vector2(0.21,0.30)
	_build_suit_textures()
	_build_room()
	mira = MiraBar.new()
	mira.position = Vector3(-3.82,0,-2.54)
	add_child(mira)
	lounge_zone = LoungeZone.new()
	lounge_zone.name = "LoungeZone"
	add_child(lounge_zone)
	casino_floor = CasinoFloor.new()
	casino_floor.name = "CasinoFloor"
	add_child(casino_floor)
	venue = preload("res://venue_expansion.gd").new()
	venue.name = "VenueExpansion"
	add_child(venue)
	curator = Curator.new()
	curator.name = "VenueArtCurator"
	add_child(curator)
	_build_side_tables()
	rail_service = RailService.new()
	add_child(rail_service)
	_cam("bar", Vector3(-3.42,2.18,0.55), Vector3(-3.82,1.22,-2.40), 44)
	splash = ChipSplash.new()
	add_child(splash)
	splash.build()
	_cam("wide",Vector3(0,4.15,6.6),Vector3(0,0.8,0),45)
	_cam("wager",Vector3(0,2.3,2.65),Vector3(0,0.94,0),38)
	_cam("board",Vector3(0.03,3.05,0.62),Vector3(0,0.92,0),44)
	_cam("showdown",Vector3(1.4,3.1,4.7),Vector3(0,0.9,0),49)
	for i in range(4):
		var rail: Vector3 = SEATS[i] * 0.48
		_cam("pocket%d" % i, rail+Vector3(0.03,1.55,0.42), rail+Vector3(0,0.94,0),40)
	cameras["wide"].make_current()
	_build_scorebug()
	var args := OS.get_cmdline_user_args()
	if not _configure_venue_bake(args):
		return
	captions_enabled = "--quiet-cast" not in args
	for arg in args:
		if arg in ["--splash-demo=0","--splash-demo=1","--splash-demo=2","--splash-demo=3"]:
			_demo_splash(int(arg.right(1)))
			return
		if arg.begins_with("--capture="):
			_capture(arg.trim_prefix("--capture="))
			return
	if "--deal-demo" in args:
		_deal_demo()
		return
	if "--smoke" in args:
		_smoke()
		return
	live = "--live" in args
	if live:
		for arg in args:
			if arg.begins_with("--recording-telemetry="):
				recording_telemetry = RecordingTelemetry.new()
				if not recording_telemetry.open_log(arg.trim_prefix("--recording-telemetry="), Engine.max_fps):
					push_error("Cannot create new recording telemetry file")
					get_tree().quit(2)
					return
		if "--native-audio" in args:
			native_audio = NativeCasinoAudio.new()
			add_child(native_audio)
			native_audio.setup({"holdem":Vector3.ZERO,"blackjack":CasinoFloor.BLACKJACK,
				"baccarat":CasinoFloor.BACCARAT,"roulette":roulette.position,
				"craps":dice_pit.position,"sic_bo":dice_pit.position,
				"slots":Vector3(CasinoFloor.SLOT_X[0],0,CasinoFloor.SLOT_Z),
				"liars_dice":dice_booth.position})
		print("RAINLINE RENDER CAP: ", Engine.max_fps, " fps (0 = uncapped)")
	audit_feed = live and "--audit-feed" in args
	if live:
		if DisplayServer.get_name() != "headless":
			_watch_capture_window("--capture-1080p" in args)
		http = HTTPRequest.new()
		http.timeout = 1.0
		http.body_size_limit = 1048576
		add_child(http)
		http.request_completed.connect(_received)
		var timer := Timer.new()
		timer.wait_time = 0.25
		timer.autostart = true
		timer.timeout.connect(_poll)
		add_child(timer)
		_poll()
	else:
		_apply(_fixture(), Time.get_ticks_msec())

func _configure_venue_bake(args: PackedStringArray) -> bool:
	var bake_file := ""
	var explicit := false
	for arg in args:
		if arg.begins_with("--stage-light-bake="):
			var receivers := VenueLightBake.candidates([self,casino_floor,venue,venue.masterplan])
			var result := VenueLightBake.author(self,receivers,arg.trim_prefix("--stage-light-bake="))
			get_tree().quit(0 if result == OK else 2)
			return false
		if arg.begins_with("--preview-light-bake="):
			bake_file = arg.trim_prefix("--preview-light-bake=")
			explicit = true
	var required := explicit or "--require-venue-bake" in args
	if not explicit and "--no-baked-venue" not in args and "--rtx-effects" in args:
		if RenderingServer.get_current_rendering_method() == "forward_plus":
			bake_file = VenueLightBake.SHIPPED_DATA
	if bake_file.is_empty() and not required:
		return true
	var receivers := VenueLightBake.candidates([self,casino_floor,venue,venue.masterplan])
	var result := VenueLightBake.activate(self,receivers,bake_file)
	if result == OK:
		return true
	var description := "Rainline baked lighting unavailable (renderer, stale layout, or missing data): " + str(result)
	if required:
		push_error(description)
		get_tree().quit(2)
		return false
	push_warning(description + "; using live lighting")
	return true

func _watch_capture_window(wants_1080p: bool) -> void:
	var window := get_window()
	# A decorated 1080p window won't fit on a 1080p desktop. Use non-exclusive
	# fullscreen only on that exact display size; don't force fullscreen on 4K.
	if wants_1080p and DisplayServer.screen_get_size(window.current_screen) == Vector2i(1920, 1080):
		window.mode = Window.MODE_FULLSCREEN
	# Wait for the OS to apply the size, then report what is actually captured.
	await get_tree().process_frame
	await get_tree().process_frame
	var report := func() -> void:
		var client := window.size
		print("RAINLINE WINDOW %dx%d (client pixels; check source size in OBS)" %
			[client.x, client.y])
		if wants_1080p and client != Vector2i(1920, 1080):
			push_warning("Rainline's client is not 1920x1080. OBS may scale it; check display and source size.")
	report.call()
	window.size_changed.connect(report)

func _process(delta: float) -> void:
	if splash_preview >= 0:
		preview_elapsed += delta
		if preview_elapsed >= 3.55:
			preview_elapsed = 0.0
			_start_chip_move(splash_preview,5)
		cast_players[splash_preview].update_pose(true,preview_elapsed,delta)
		return
	if (live or not state.is_empty()) and not capturing:
		_select(Time.get_ticks_msec())
		pose_elapsed += delta
		for i in range(cast_players.size()):
			cast_players[i].update_pose(i == table_actor, pose_elapsed, delta)
		if seen_transfer >= 0 and cast_players[seen_transfer].transfer < 0:
			seen_transfer = -1
		if recording_telemetry != null:
			var activity: Variant = state.get("model_activity", {})
			recording_telemetry.tick(Time.get_ticks_usec(), recording_shot, recording_fresh,
				int(state.get("event_sequence", -1)), str(activity.get("source", "")) if activity is Dictionary else "")

func _physics_process(delta: float) -> void:
	splash.tick(delta)

func _poll() -> void:
	if http.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		http.request("http://127.0.0.1:8765/state")

func _received(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if parsed is Dictionary and parsed.get("players") is Array and parsed.get("community_cards") is Array:
			_apply(parsed, Time.get_ticks_msec())

func _apply(snapshot: Dictionary, now: int) -> void:
	if snapshot.get("hand_number") != state.get("hand_number") or snapshot.get("spectator_session") != state.get("spectator_session"):
		_clear_chip_moves()
		_clear_action()
	var wager_seat := chip_cues.observe(snapshot)
	if native_audio != null:
		native_audio.observe_action(snapshot,chip_cues.action_verb,chip_cues.action_seat)
	var phase := str(snapshot.get("stage","")).to_lower()
	if chip_cues.action_seat >= 0 and phase in Director.LIVE_STAGES:
		action_actor = chip_cues.action_seat
		action_at = now
		action_street = phase
		action_copy = "%s %s" % [NAMES[action_actor], ACTION_NAMES[chip_cues.action_verb]]
		if chip_cues.action_total > 0:
			action_copy += " %d" % chip_cues.action_total
		if chip_cues.action_verb in ["check", "fold"]:
			cast_players[action_actor].react(chip_cues.action_verb)
	if wager_seat >= 0 and phase in Director.LIVE_STAGES:
		var blinds: Variant = snapshot.get("blinds")
		var blind := _display_count(blinds.get("big")) if blinds is Dictionary else ""
		var pot := _display_count(state.get("pot"))
		var count := ChipSplash.level(chip_cues.wager_verb,chip_cues.wager_amount,pot.to_int(),blind.to_int())
		# Re-raises still get the basic hand gesture; they cannot steal the
		# current chip shot or interrupt the wide recovery beat.
		if count > 0 and (splash.amount > 0 or not director.can_start_wager(now, ceili(ChipSplash.END * 1000.0))):
			count = 0
		_start_chip_move(wager_seat,count,phase)
		if count > 0:
			chip_copy = action_copy
	if phase == "showdown":
		splash.clear()
		splash_street = ""
	if deals_enabled:
		deal.observe(snapshot, now)
	if snapshot.get("spectator_session") != state.get("spectator_session"):
		rail_service.reset()
		roulette.clear()
	lounge.observe(snapshot, now)
	state = snapshot
	feed_ms = now
	var community: Array = state.get("community_cards", [])
	for i in range(5):
		_write_card(board[i], community[i] if i < community.size() else null)
	var players: Array = state.get("players", [])
	for i in range(4):
		var player: Variant = players[i] if i < players.size() else null
		var cards: Variant = player.get("hole_cards") if player is Dictionary else null
		var chips: Variant = player.get("chips", 0) if player is Dictionary else 0
		_apply_stack(i, chips)
		for j in range(2):
			_write_card(pockets[i][j], cards[j] if cards is Array and j < cards.size() else null)
	_select(now)

const DiceBooth = preload("res://dice_booth.gd")
var dice_booth: Node3D
var blackjack_cards: Array[Array] = []
var blackjack_totals: Array[Label3D] = []
var blackjack_showing := false
var blackjack_cards_key := ""
var roulette: Node3D
var dice_pit: Node3D
var venue: Node3D
var baccarat_cards: Array[Array] = []
var baccarat_totals: Array[Label3D] = []
var baccarat_pick_rings: Array[MeshInstance3D] = []
var baccarat_showing := false
var baccarat_cards_key := ""

func _build_side_tables() -> void:
	var booth_at: Vector3 = venue.GHOST_TABLE
	dice_booth = DiceBooth.new()
	dice_booth.position = booth_at
	add_child(dice_booth)
	_cam("side_liars_dice", booth_at + Vector3(0, 0.99, 0.85), booth_at + Vector3(0, 0.54, 0.048), 39)
	var atlas := cast_players[0]
	orbit_home = atlas.transform
	atlas.chair.reparent(self, true)
	var orbit_approach: PackedVector3Array = venue.game_route("slots")
	orbit_approach.append(Vector3(-8.48,0,12.5))
	orbit_walk.build(orbit_home.origin, orbit_approach)
	var vega := cast_players[1]
	vega_home = vega.transform
	vega.chair.reparent(self, true)
	vega_walk.build(vega_home.origin, venue.game_route("blackjack"),
		[Vector3(2.50,0,2.23),Vector3(2.50,0,3.10),Vector3(0,0,4.30)],
		venue.GAME_APPROACHES["blackjack"])
	travel_paths = [orbit_walk,vega_walk]
	travel_homes = [orbit_home,vega_home]
	for seat in [2,3]:
		var actor := cast_players[seat]
		var home := actor.transform
		var sign_x := signf(home.origin.x)
		actor.chair.reparent(self,true)
		var path := OrbitWalk.new()
		var game: String = TRAVEL_GAMES[seat]
		path.build(home.origin,venue.game_route(game),
			[Vector3(sign_x*2.50,0,-1.20),Vector3(sign_x*3.16,0,-1.20),
			Vector3(sign_x*3.16,0,3.10),Vector3(0,0,4.30)],
			venue.GAME_APPROACHES[game])
		travel_paths.append(path)
		travel_homes.append(home)
	_cam("orbit_walk", Vector3(0,2.1,6.5), Vector3(0,1.2,3.5), 59)
	var floor_shadow := PlaneMesh.new()
	floor_shadow.size = Vector2(1.06,1.32)
	var shadow_shader := Shader.new()
	shadow_shader.code = """shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
void fragment() {
	float r = length((UV - vec2(0.5)) * 2.0);
	ALBEDO = vec3(0.015);
	ALPHA = 0.58 * (1.0 - smoothstep(0.19, 1.0, r));
}"""
	var ink := ShaderMaterial.new()
	ink.shader = shadow_shader
	orbit_contact = _mesh(floor_shadow, Vector3.ZERO, ink)
	orbit_contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	orbit_contact.hide()
	var orbit := Vector3(CasinoFloor.SLOT_X[0], 0, CasinoFloor.SLOT_Z)
	_cam("side_slots", orbit + Vector3(-0.23,1.74,2.10), orbit + Vector3(0,1.54,0.17), 39)
	_cam("orbit_control",Vector3(-7.10,1.94,12.55),Vector3(-8.04,1.27,10.96),50)
	var blackjack_spot := CasinoFloor.BLACKJACK
	_cam("side_blackjack", blackjack_spot + Vector3(-0.19, 2.33, 1.05), blackjack_spot + Vector3(0, 0.82, 0.02), 42)
	_build_blackjack_cards(blackjack_spot)
	var baccarat_spot := CasinoFloor.BACCARAT
	_cam("side_baccarat", baccarat_spot + Vector3(-0.19, 2.56, 1.09), baccarat_spot + Vector3(0, 0.82, 0.02), 42)
	_build_baccarat_table(baccarat_spot)
	var RouletteSet = preload("res://roulette_set.gd")
	roulette = RouletteSet.new()
	roulette.position = RouletteSet.LOCATION
	add_child(roulette)
	_cam("side_roulette", roulette.position + Vector3(-0.10, 2.67, 1.14), roulette.position + Vector3(0, 1.0, 0), 51)
	var DicePit = preload("res://dice_pit.gd")
	dice_pit = DicePit.new()
	dice_pit.position = DicePit.LOCATION
	add_child(dice_pit)
	for name in ["craps", "sic_bo"]:
		_cam("side_" + name, dice_pit.position + Vector3(0,2.27,1.31), dice_pit.position + Vector3(0,0.94,0), 46)

func _build_blackjack_cards(spot: Vector3) -> void:
	for lane in range(2):
		var z := CasinoFloor.PLAYER_ROW_Z if lane == 0 else CasinoFloor.HOUSE_ROW_Z
		var cards: Array[Label3D] = []
		for i in range(12):
			var face := _card(spot + Vector3(0, 0.876, z))
			cards.append(face)
		blackjack_cards.append(cards)
		var strip := _glyph(self, "BlackjackTotal%d" % lane, spot + Vector3(-0.49, 0.887, z+0.047), 0.00068)
		strip.font_size = 65
		strip.modulate = Color("#e8d3ae") if lane == 1 else Color("#a1ffdf")
		blackjack_totals.append(strip)

func _blackjack_total(raw: Variant) -> String:
	if not raw is Dictionary:
		return "—"
	var value := _display_count(raw.get("value"))
	if not value.is_valid_int() or value.to_int() > 100:
		return "—"
	return ("SOFT " if raw.get("soft") == true else "") + value

func _blackjack_clear() -> void:
	if not blackjack_showing:
		return
	for lane in blackjack_cards:
		for face: Label3D in lane:
			_write_card(face, null)
			_present_card(face, false, false)
	for totals in blackjack_totals:
		totals.hide()
	blackjack_showing = false
	blackjack_cards_key = ""

func _render_blackjack(frame: Dictionary) -> void:
	blackjack_showing = true
	var hidden: bool = frame.get("dealer_hole_hidden") == true
	var settled: bool = frame.get("settled") == true
	var key := str([frame.get("left"), frame.get("right"), hidden])
	var update_cards := key != blackjack_cards_key
	blackjack_cards_key = key
	for lane in range(2):
		var hole := lane == 1 and hidden
		if update_cards:
			var source: Variant = frame.get("left" if lane == 0 else "right")
			var shown: Array = source.slice(0, 12) if source is Array else []
			# Do not even write a rank/suit to the covered card. Ignore extra
			# dealer ranks if a contradictory feed says the hole is still hidden.
			if hole:
				shown = shown.slice(0, 1)
			var count := shown.size() + int(hole)
			var space := minf(0.141, 0.765 / maxf(1.0, count - 1.0))
			var scale_factor := minf(0.60, space / 0.235)
			for i in range(blackjack_cards[lane].size()):
				var face: Label3D = blackjack_cards[lane][i]
				var mesh: MeshInstance3D = face.get_parent()
				_write_card(face, shown[i] if i < shown.size() else null)
				_present_card(face, i < shown.size(), true)
				mesh.position.x = CasinoFloor.BLACKJACK.x + 0.17 + (i - (count - 1.0)*0.5) * space
				mesh.scale = Vector3.ONE * scale_factor
				# Render the empty placeholder with the same opaque sealed material.
				if hole and i == 1 and shown.size() == 1:
					_present_card(face, false, false)
					mesh.visible = true
		var panel := blackjack_totals[lane]
		panel.text = ("UP " + _blackjack_total(frame.get("dealer_up_total")) if hole else
			_blackjack_total(frame.get("player_total" if lane == 0 else "dealer_total")))
		panel.show()
	var note := str(frame.get("note", ""))
	var word: String = {"left_card":"PLAYER CARD", "hit":"HIT", "stand":"STAND",
		"win":"PLAYER WINS", "loss":"DEALER WINS", "push":"PUSH",
		"blackjack":"BLACKJACK", "dealer_blackjack":"DEALER BLACKJACK",
		"bust":"PLAYER BUSTS", "dealer_bust":"DEALER BUSTS"}.get(note, "BLACKJACK")
	var dealer: Variant = frame.get("right")
	if note == "right_card":
		word = "DEALER SHOWS UPCARD" if hidden else ("DEALER REVEALS" if dealer is Array and dealer.size() == 2 else "DEALER DRAWS")
	if frame.get("source") == "offline_fallback":
		word = "STAND / MODEL OFFLINE"
	elif note == "stand" and frame.get("source") == "house_rule":
		word = "PLAYER COMPLETE"
	if settled and (frame.get("delta") is float or frame.get("delta") is int):
		word += " / %+d CHIPS" % clampi(int(frame["delta"]), -800, 800)
	score_line.text = "BLACKJACK   /   " + NAMES[int(frame["seat"])]
	shot_line.text = word
	action_line.hide()
	captions.hide()

func _build_baccarat_table(spot: Vector3) -> void:
	for lane in range(2):
		var z := CasinoFloor.PLAYER_ROW_Z if lane == 0 else CasinoFloor.HOUSE_ROW_Z
		var cards: Array[Label3D] = []
		for i in range(3):
			var x := -0.10 + 0.155 * i + (0.045 if i == 2 else 0.0)
			var face := _card(spot + Vector3(x, 0.878, z))
			face.get_parent().scale = Vector3.ONE * 0.58
			cards.append(face)
		baccarat_cards.append(cards)
		var strip := _glyph(self, "BaccaratTotal%d" % lane, spot + Vector3(-0.493, 0.889, z + 0.048), 0.00069)
		strip.font_size = 64
		baccarat_totals.append(strip)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.093
	ring.outer_radius = 0.102
	ring.rings = 24
	ring.ring_segments = 8
	var mint := _mat(Color("#a6fbe4"))
	mint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in range(3):
		var marker := _mesh(ring, spot + Vector3((i - 1) * 0.49, 0.881, 0.32), mint)
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.hide()
		baccarat_pick_rings.append(marker)

func _baccarat_clear() -> void:
	if not baccarat_showing:
		return
	baccarat_showing = false
	baccarat_cards_key = ""
	for lane in baccarat_cards:
		for face: Label3D in lane:
			_write_card(face, null)
			_present_card(face, false, false)
	for total in baccarat_totals:
		total.hide()
	for marker in baccarat_pick_rings:
		marker.hide()

func _render_baccarat(frame: Dictionary) -> void:
	baccarat_showing = true
	var settled: bool = frame.get("settled") == true
	var pick := str(frame.get("pick", ""))
	var note := str(frame.get("note", ""))
	if pick not in ["player", "tie", "banker"] and note in ["player", "tie", "banker"]:
		pick = note
	var winning := str(frame.get("winning_side", "")) if settled else ""
	var key := str([frame.get("left"), frame.get("right")])
	var cards_changed := key != baccarat_cards_key
	baccarat_cards_key = key
	for lane in range(2):
		var side := "player" if lane == 0 else "banker"
		var source: Variant = frame.get("left" if lane == 0 else "right")
		var visible_cards: Array = source.slice(0, 3) if source is Array else []
		if cards_changed:
			for i in range(3):
				var face: Label3D = baccarat_cards[lane][i]
				_write_card(face, visible_cards[i] if i < visible_cards.size() else null)
				_present_card(face, i < visible_cards.size(), true)
		var total := _display_count(frame.get(side + "_total"))
		baccarat_totals[lane].text = total if total.is_valid_int() and total.to_int() < 10 else "—"
		baccarat_totals[lane].modulate = Color("#ffe09e") if winning in [side, "tie"] else Color("#d0f0f0")
		baccarat_totals[lane].show()
	for i in range(3):
		baccarat_pick_rings[i].visible = pick == ["player", "tie", "banker"][i]
	score_line.text = "BACCARAT / " + NAMES[int(frame["seat"])]
	if pick in ["player", "tie", "banker"]:
		score_line.text += " PICKS " + pick.to_upper()
	var beat := "PICKS " + pick.to_upper() if note in ["player", "banker", "tie"] else "TWO HANDS"
	if note == "left_card" or note == "right_card":
		var hand: Variant = frame.get("left" if note == "left_card" else "right")
		beat = ("PLAYER" if note == "left_card" else "BANKER") + (
			" DRAWS THIRD" if hand is Array and hand.size() == 3 else " CARD")
	if settled:
		if winning == "tie":
			beat = "TIE / PICK WINS" if pick == "tie" else "TIE / PUSH"
		elif winning in ["player", "banker"]:
			beat = winning.to_upper() + (" WINS / PICK WINS" if pick == winning else " WINS / PICK MISSED")
		if frame.get("delta") is int or frame.get("delta") is float:
			beat += " / %+d CHIPS" % clampi(int(frame["delta"]), -800, 800)
	shot_line.text = beat
	action_line.hide()
	captions.hide()

func _public_vote(fresh: bool) -> Dictionary:
	var frame: Variant = state.get("side_table")
	if not fresh or str(state.get("stage", "")).to_lower() != "showdown" or state.get("next_to_act") != null:
		return {}
	if not frame is Dictionary or frame.get("game") != "vote" or frame.get("hand") != state.get("hand_number"):
		return {}
	if not VOTE_TABLES.has(frame.get("target")) or not frame.get("passed") is bool:
		return {}
	for field in ["move", "stay", "abstain", "eligible"]:
		var amount := _display_count(frame.get(field))
		if not amount.is_valid_int() or amount.to_int() > NAMES.size():
			return {}
	var yes := int(frame["move"])
	var count := int(frame["eligible"])
	if count <= 0 or yes + int(frame["stay"]) + int(frame["abstain"]) != count or frame["passed"] != (yes*2 > count):
		return {}
	return frame

func _orbit_travel(side: String, now: int) -> bool:
	orbit_control_shot = false
	casino_floor.set_orbit_control(0.0)
	var raw: Variant = state.get("side_table")
	var seat := -1
	if raw is Dictionary:
		for i in range(TRAVEL_GAMES.size()):
			if side == "side_"+TRAVEL_GAMES[i] and raw.get("seat") == i and raw.get(TRAVEL_FLAGS[i]) == true:
				seat = i
				break
	for i in range(travel_paths.size()):
		if i != seat and cast_players[i].traveling:
			cast_players[i].transform = travel_homes[i]
			cast_players[i].reset_orbit_stride()
	if seat < 0:
		if native_audio != null:
			native_audio.walk_idle()
		orbit_walk_key = ""
		orbit_press_key = ""
		orbit_contact.hide()
		return false
	var walker := cast_players[seat]
	var home: Transform3D = travel_homes[seat]
	var road: RefCounted = travel_paths[seat]
	var duration_ms: int = TRAVEL_MS[seat]
	var full_seconds := float(duration_ms)*0.001
	var note := str(raw.get("note", ""))
	var walking := note in ["walk_out", "walk_back"]
	var returning := note == "walk_back"
	var home_direction := -home.basis.z
	var end_direction := Vector3.FORWARD
	if seat == 0:
		var control_offset: Vector3 = casino_floor.orbit_control_surface()-OrbitWalk.PARK
		control_offset.y = 0.0
		end_direction = control_offset.normalized()
	var distance: float = road.length
	var stand := 1.0
	var moving := 0.0
	var direction := end_direction
	if walking:
		var stamp: Variant = raw.get("walk_started_ms")
		var duration := _display_count(raw.get("walk_ms"))
		if not duration.is_valid_int() or duration.to_int() != duration_ms or not (stamp is float or stamp is int) or not is_finite(float(stamp)):
			if walker.traveling:
				walker.transform = home
				walker.reset_orbit_stride()
			if native_audio != null:
				native_audio.walk_idle()
			orbit_walk_key = ""
			orbit_contact.hide()
			return false
		var key := "%s/%s/%s/%s/%s" % [state.get("spectator_session"), state.get("hand_number"), seat, note, stamp]
		if key != orbit_walk_key:
			orbit_walk_key = key
			var transport_ms := clampi(roundi(Time.get_unix_time_from_system()*1000.0-float(stamp)),0,duration_ms) if live else 0
			orbit_walk_first = now - transport_ms
		var seconds := clampf(float(now-orbit_walk_first)*0.001,0.0,full_seconds)
		var progress := clampf((seconds-0.70)/(full_seconds-1.45),0.0,1.0)
		# A short acceleration/deceleration at each end keeps feet from
		# cycling at full stride while the actor is standing or sitting.
		var eased := progress + 0.045*sin(-progress*TAU)
		var traveled: float = road.length*eased
		distance = road.length-traveled if returning else traveled
		stand = smoothstep(0.0,0.78,seconds) if not returning else 1.0-smoothstep(full_seconds-0.84,full_seconds,seconds)
		moving = smoothstep(0.0,0.09,progress)*(1.0-smoothstep(0.91,1.0,progress))
		direction = road.heading(distance,returning)
		var start_dir := end_direction if returning else home_direction
		var finish_dir := home_direction if returning else end_direction
		direction = _walk_turn(start_dir,direction,smoothstep(0.25,1.3,seconds))
		direction = _walk_turn(direction,finish_dir,smoothstep(full_seconds-1.4,full_seconds-0.25,seconds))
	walker.position = road.point(distance)
	walker.look_at(walker.position+direction)
	var gait_distance: float = road.length-distance if returning else distance
	walker.pose_orbit_stride(gait_distance, stand, moving)
	if seat == 0 and note == "activate":
		_orbit_press(walker,raw,now)
	else:
		orbit_press_key = ""
	if native_audio != null:
		if walking and stand > 0.85:
			native_audio.walk_step(orbit_walk_key,gait_distance,moving,walker,now)
		else:
			native_audio.walk_idle()
	orbit_contact.position = walker.position + Vector3(0,0.031,0)
	orbit_contact.rotation.y = walker.rotation.y
	orbit_contact.visible = stand > 0.42
	if walking:
		var cam: Camera3D = cameras["orbit_walk"]
		cam.position = road.camera_position(distance)
		cam.look_at(walker.position+Vector3.UP*1.02)
	return walking

func _orbit_press(walker: TablePlayer, raw: Dictionary, now: int) -> void:
	var stamp: Variant = raw.get("activate_started_ms")
	if not (stamp is int or stamp is float) or not is_finite(float(stamp)) or raw.get("activate_ms") != ORBIT_PRESS_MS:
		return
	var key := "%s/%s/%s" % [state.get("spectator_session"),state.get("hand_number"),stamp]
	if key != orbit_press_key:
		orbit_press_key = key
		var offset := clampi(roundi(Time.get_unix_time_from_system()*1000.0-float(stamp)),0,ORBIT_PRESS_MS) if live else 0
		orbit_press_first = now-offset
	var age := clampf(float(now-orbit_press_first)*0.001,0.0,2.4)
	var amount := smoothstep(0.20,0.85,age)*(1.0-smoothstep(1.38,2.08,age))
	casino_floor.set_orbit_control(smoothstep(0.88,1.0,amount))
	walker.pose_control_press(casino_floor.orbit_control_surface(),amount)
	orbit_control_shot = true

func _walk_turn(a: Vector3, b: Vector3, amount: float) -> Vector3:
	var yaw := lerp_angle(atan2(a.x,a.z),atan2(b.x,b.z),amount)
	return Vector3(sin(yaw),0,cos(yaw))

func _side_shot(fresh: bool) -> String:
	if not fresh or str(state.get("stage", "")).to_lower() != "showdown" or state.get("next_to_act") != null:
		return ""
	var frame: Variant = state.get("side_table")
	if not frame is Dictionary or frame.get("hand") != state.get("hand_number"):
		return ""
	var shot := "side_" + str(frame.get("game",""))
	if shot not in ["side_slots", "side_liars_dice", "side_blackjack", "side_baccarat", "side_roulette", "side_craps", "side_sic_bo"]:
		return ""
	var raw: Variant = frame.get("seat")
	var latest := _display_count(raw)
	if not latest.is_valid_int() or latest.to_int() >= NAMES.size():
		return ""
	return shot

func _dice_name(variant: Variant) -> String:
	var seat := _display_count(variant)
	return NAMES[seat.to_int()] if seat.is_valid_int() and seat.to_int() < NAMES.size() else "UNKNOWN"

func _render_dice(frame: Dictionary) -> void:
	var settled: bool = frame.get("settled") == true
	var revealed: bool = DiceBooth.valid_reveal(frame)
	var seats: Array[String] = [_dice_name(frame.get("seat")), _dice_name(frame.get("opponent"))]
	score_line.text = "LIAR’S DICE / %s & %s" % seats
	var bid: Variant = frame.get("bid")
	var bid_copy := ""
	var face_copy := ""
	if bid is Array and bid.size() == 2:
		var quantity := _display_count(bid[0])
		face_copy = _display_count(bid[1])
		bid_copy = "%s × FACE %s" % [quantity, face_copy] if quantity.is_valid_int() and face_copy.is_valid_int() else ""
	var actor := _dice_name(frame.get("actor"))
	var winner := _dice_name(frame.get("winner"))
	var active_side := seats.find(actor) if not settled else -1
	var winner_side := seats.find(winner) if revealed or (settled and frame.get("note") == "forfeit") else -1
	dice_booth.present(frame.get("rolls") if revealed else null, face_copy.to_int() if revealed else 0,
		seats, active_side, winner_side)
	match frame.get("note"):
		"bid": shot_line.text = "%s BIDS %s" % [actor, bid_copy]
		"called": shot_line.text = "%s CALLS / %s" % [actor, bid_copy]
		"reveal":
			if revealed:
				var found := _display_count(frame.get("found"))
				var holds: bool = frame.get("winner") == frame.get("bidder")
				var outcome := "BID HOLDS" if holds else "BLUFF CAUGHT"
				shot_line.text = "%s WINS / %s / %s FOUND" % [winner, outcome, found]
			else:
				shot_line.text = "RESULT UNAVAILABLE"
		"forfeit": shot_line.text = "%s WINS / MODEL UNAVAILABLE" % _dice_name(frame.get("winner"))
		"pass": shot_line.text = "NO BID / MODEL UNAVAILABLE"
		_: shot_line.text = "%s TO ACT%s" % [actor, "" if bid_copy.is_empty() else " / BID " + bid_copy]
	action_line.hide()
	captions.hide()

func _render_side(shot: String, now: int) -> void:
	if shot not in ["side_craps", "side_sic_bo"] and dice_pit.active:
		dice_pit.clear()
	if shot != "side_roulette":
		roulette.clear()
	if shot != "side_blackjack":
		_blackjack_clear()
	if shot != "side_liars_dice":
		dice_booth.clear_presentation()
	if shot != "side_baccarat":
		_baccarat_clear()
	if shot == "side_slots":
		var frame: Dictionary = state["side_table"]
		var raw: Variant = frame.get("reels")
		var reels: Array = raw if raw is Array else []
		if frame.get("note") in ["walk_out", "walk_back", "activate"]:
			casino_floor.show_orbit(false, [], false, now)
			return
		var settled: bool = frame.get("settled") == true
		var outcome: String = casino_floor.orbit_result(reels, frame.get("note"), frame.get("delta")) if settled else ""
		var delta := int(frame["delta"]) if not outcome.is_empty() else 0
		var win_key := ""
		if outcome == "win":
			win_key = "%s/%s/%s" % [state.get("spectator_session"), frame.get("hand"), frame.get("seq", 0)]
		casino_floor.show_orbit(true, reels, settled, now, win_key, delta, not outcome.is_empty())
		score_line.text = "ORBIT SLOTS   /   " + NAMES[int(frame["seat"])]
		shot_line.text = "AI CHOSE TO SPIN" if frame.get("note") == "spin" else "REELS LOCKED %d / 3" % casino_floor.orbit_locks
		if settled:
			if outcome.is_empty():
				shot_line.text = "RESULT UNAVAILABLE"
			else:
				var label: String = {"win":"TRIPLE MATCH","push":"PAIR / BREAK EVEN","loss":"NO MATCH"}[outcome]
				shot_line.text = label + " / %+d CHIPS" % delta
		action_line.hide()
		captions.hide()
		return
	casino_floor.show_orbit(false, [], false, now)
	if shot in ["side_craps", "side_sic_bo"]:
		var dice_frame: Dictionary = state["side_table"]
		score_line.text = ("CRAPS" if shot == "side_craps" else "SIC BO") + " / " + NAMES[int(dice_frame["seat"])]
		shot_line.text = dice_pit.present(dice_frame, now)
		action_line.hide()
		captions.hide()
		return
	if shot == "side_roulette":
		var frame: Dictionary = state["side_table"]
		score_line.text = "ROULETTE / " + NAMES[int(frame["seat"])]
		shot_line.text = roulette.present(frame, now)
		action_line.hide()
		captions.hide()
		return
	if shot == "side_liars_dice":
		_render_dice(state["side_table"])
		return
	if shot == "side_blackjack":
		_render_blackjack(state["side_table"])
		return
	if shot == "side_baccarat":
		_render_baccarat(state["side_table"])

func _select(now: int) -> void:
	var fresh := not live or now - feed_ms < 2500
	var selected: String = director.choose(state, now, fresh)
	_update_table_cue(fresh)
	var phase := str(state.get("stage", "")).to_lower()
	if splash.settled and phase != splash_street:
		splash.clear()
		splash_street = ""
	if fresh and splash.amount > 0:
		selected = "wager"
	elif fresh and cameras["wager"].current:
		selected = director.after_wager(now)
	if not fresh:
		deal.clear()
		_clear_chip_moves()
		chip_cues.reset()
		_clear_action()
	# Keep the deal in frame instead of showing a different player's close-up.
	# An existing wager shot retains priority; the director still owns cut timing.
	if fresh and phase != "showdown" and deal.board_active(now) and selected.begins_with("pocket"):
		selected = director.cut("wide", now)
	# The engine gives service a head start; the viewer also protects it
	# against poll jitter or delayed delivery cue receipt.
	var service_active := fresh and lounge.order_mode and lounge.visible(now)
	var side := "" if service_active else _side_shot(fresh)
	orbit_walk_shot = _orbit_travel(side, now)
	if not side.is_empty():
		selected = "orbit_walk" if orbit_walk_shot else ("orbit_control" if orbit_control_shot else side)
	_pose_dealer(deal.motion(now) if fresh else 0.0)
	recording_shot = selected
	recording_fresh = fresh and not state.is_empty()
	var cam: Camera3D = cameras[selected]
	if not cam.current:
		cam.make_current()
	for i in range(board.size()):
		var flight := deal.board_progress(i, now)
		_pose_dealt_card(board[i], flight)
		_present_card(board[i], fresh and flight >= 0.0, fresh and flight >= 0.90)
	var players: Array = state.get("players", [])
	var shown := 0
	for i in range(4):
		var player: Variant = players[i] if i < players.size() else null
		var eligible: bool = player is Dictionary and not player.get("folded", false) and not player.get("eliminated", false)
		var show_rank: bool = fresh and eligible and (selected == "pocket%d" % i or selected == "showdown")
		for j in range(2):
			var rank: Label3D = pockets[i][j]
			var flight := deal.pocket_progress(i, j, now)
			_pose_dealt_card(rank, flight)
			_present_card(rank, fresh and eligible and flight >= 0.0, show_rank and flight >= 1.0)
			shown += int(rank.visible)
	var vote := _public_vote(fresh)
	var has_side_hud := not side.is_empty() or not vote.is_empty()
	if side_hud_was_visible and not has_side_hud:
		score_signature = ""
	side_hud_was_visible = has_side_hud
	_update_scorebug(selected, fresh)
	_update_action_line(now, selected, phase, fresh)
	_render_side("" if orbit_walk_shot or orbit_control_shot else side, now)
	if not vote.is_empty():
		score_line.text = "TABLE VOTE   /   " + VOTE_TABLES[vote["target"]]
		shot_line.text = ("%d / %d FOR THE MOVE   /   " % [vote["move"],vote["eligible"]]) + ("APPROVED" if vote["passed"] else "STAY AT HOLD’EM")
		action_line.hide()
	elif orbit_control_shot:
		score_line.text = "ATLAS   /   ORBIT ARCADE"
		shot_line.text = "ACTIVATING THE SPIN CONTROL"
		action_line.hide()
	elif orbit_walk_shot:
		var destination: String = VOTE_TABLES[state["side_table"]["game"]]
		var seat: int = int(state["side_table"]["seat"])
		score_line.text = NAMES[seat] + "   /   " + destination
		shot_line.text = "RETURNING TO HOLD’EM" if state["side_table"]["note"] == "walk_back" else ("WALKING TO THE ARCADE" if seat == 0 else "WALKING TO " + destination)
		action_line.hide()
	# Don't make a new idle banter cue compete with a deal or executed action.
	var talk_seat := table_actor if action_line.text.ends_with(" ON TURN") else -1
	talk.step(now, captions_enabled and fresh and phase in Director.LIVE_STAGES,
		_display_count(state.get("hand_number")), phase, talk_seat)
	_present_caption(talk.speaker, talk.line)
	_update_lounge_panel(now, fresh)
	if native_audio != null:
		native_audio.observe(state, fresh, side if not orbit_walk_shot and not orbit_control_shot else "")
	if audit_feed:
		var active := 0
		for other in cameras.values():
			active += int(other.current)
		var info := "%s hand=%d fresh=%s ranks=%d hud=[%s / %s] cue=%d speaker=%d chip=%d splash=%d impacts=%d cameras=%d" % [selected, int(state.get("hand_number", 0)), fresh, shown, score_line.text, shot_line.text, table_actor, talk.speaker, seen_transfer, splash.visible_chips(), splash.impacts, active]
		if info != audit_signature:
			audit_signature = info
			print("FEED ", info)

func _clear_action() -> void:
	action_copy = ""
	action_actor = -1
	chip_copy = ""
	for actor in cast_players:
		actor.react("")

func _update_action_line(now: int, shot: String, phase: String, fresh: bool) -> void:
	var line := ""
	if fresh and phase in Director.LIVE_STAGES:
		if shot == "wager":
			line = chip_copy
		elif not action_copy.is_empty() and action_street == phase and (table_actor == action_actor or (table_actor < 0 and now - action_at < 1800)):
			# The engine keeps next_to_act on the player until the result beat ends.
			# Don't flash "ON TURN" for someone whose action already landed.
			line = action_copy
		elif deal.board_active(now):
			line = "DEALING " + phase.to_upper()
		elif phase == "pre-flop" and deal.motion(now) > 0.0:
			line = "DEALING POCKETS"
		elif table_actor >= 0:
			line = NAMES[table_actor] + " ON TURN"
	if action_line.text != line:
		action_line.text = line
		action_line.visible = not line.is_empty()
	if audit_feed and action_audit != line:
		action_audit = line
		print("BEAT ", now, " ", line if not line.is_empty() else "CLEAR")

func _start_chip_move(seat: int, splash_count: int = 0, phase: String = "pre-flop") -> void:
	var start: Vector3 = chip_positions[seat]
	var finish := start - Vector3(start.x,0,start.z).normalized() * 0.135
	cast_players[seat].trigger_transfer(start,finish)
	seen_transfer = seat
	if splash_count > 0:
		splash_actor = seat
		splash_street = phase
		_aim_wager_cam(seat)
		splash.trigger(finish,splash_count,Color(TablePlayer.SIGNALS[seat]))

func _clear_chip_moves() -> void:
	splash.clear()
	splash_actor = -1
	splash_street = ""
	for actor in cast_players:
		if actor.transfer >= 0:
			actor.cancel_transfer()
	seen_transfer = -1

# Use only the validated current player and a real betting street.
func _update_table_cue(fresh: bool) -> void:
	var next := -1
	var actor: Variant = state.get("next_to_act")
	var seats: Variant = state.get("players")
	var phase := str(state.get("stage", "")).to_lower()
	if fresh and phase in Director.LIVE_STAGES and (actor is int or actor is float):
		if actor >= 0 and actor < 4 and floor(float(actor)) == actor and seats is Array and seats.size() == 4:
			var candidate: Variant = seats[int(actor)]
			if candidate is Dictionary and not candidate.get("folded", false) and not candidate.get("eliminated", false):
				next = int(actor)
	if table_actor != next:
		table_actor = next
		table_surface.set_shader_parameter("acting_seat", table_actor)

func _hud_label(value: String, size: int, tone: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tone)
	return label

func _build_scorebug() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(40, 38)
	panel.custom_minimum_size.x = 426
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0c1420f2")
	style.border_color = Color("#6ecdc1")
	style.border_width_left = 4
	style.set_corner_radius_all(6)
	style.content_margin_left = 21
	style.content_margin_right = 21
	style.content_margin_top = 13
	style.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 4)
	panel.add_child(lines)
	lines.add_child(_hud_label("RAINLINE ROOM    /    SIMULATION ONLY", 18, Color("#92d8cc")))
	score_line = _hud_label("", 27, Color("#fff4e2"))
	shot_line = _hud_label("", 21, Color("#becbd7"))
	lines.add_child(score_line)
	lines.add_child(shot_line)
	action_line = _hud_label("", 25, Color("#b0f7e6"))
	lines.add_child(action_line)
	action_line.hide()
	_update_scorebug("wide", false)
	_build_caption(layer)
	_build_lounge_panel(layer)

func _build_lounge_panel(layer: CanvasLayer) -> void:
	lounge_panel = PanelContainer.new()
	lounge_panel.position = Vector2(1300, 34)
	lounge_panel.custom_minimum_size.x = 555
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("#160f1fea")
	skin.border_color = Color("#d592bd")
	skin.border_width_left = 4
	skin.set_corner_radius_all(6)
	skin.content_margin_left = 20
	skin.content_margin_right = 20
	skin.content_margin_top = 12
	skin.content_margin_bottom = 12
	lounge_panel.add_theme_stylebox_override("panel", skin)
	layer.add_child(lounge_panel)
	var lines := VBoxContainer.new()
	lounge_panel.add_child(lines)
	lines.add_child(_hud_label("MIRA-7   /   FICTIONAL AI LOUNGE", 20, Color("#e9b5db")))
	lounge_drink = _hud_label("", 27, Color.WHITE)
	lines.add_child(lounge_drink)
	lounge_stats = _hud_label("", 21, Color("#ddd5e5"))
	lines.add_child(lounge_stats)
	lounge_panel.hide()

func _update_lounge_panel(now: int, fresh: bool) -> void:
	if not fresh:
		lounge.reset()
		rail_service.reset()
	var shown := fresh and lounge.visible(now) and lounge.seat >= 0
	if shown and not lounge_panel.visible:
		lounge_drink.text = "%s  /  %s" % [NAMES[lounge.seat], lounge.drink]
		lounge_drink.add_theme_color_override("font_color", lounge.tint)
		lounge_stats.text = lounge.stats
	lounge_panel.visible = shown
	mira.pose(float(now - lounge.served_at) / 1000.0 if shown else -1.0, lounge.tint)
	rail_service.update_service(lounge.seat if shown else -1, lounge.served_at, now, lounge.tint)
	if audit_feed and shown != lounge_audit:
		lounge_audit = shown
		print("LOUNGE ", "BEGIN " + lounge_drink.text + " | " + lounge.stats if shown else "CLEAR")

func _build_caption(layer: CanvasLayer) -> void:
	captions = PanelContainer.new()
	captions.position = Vector2(612, 931)
	captions.custom_minimum_size.x = 696
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("#101722f5")
	skin.border_color = Color("#40545f")
	skin.border_width_top = 2
	skin.set_corner_radius_all(8)
	skin.content_margin_left = 18
	skin.content_margin_right = 18
	skin.content_margin_top = 9
	skin.content_margin_bottom = 11
	captions.add_theme_stylebox_override("panel", skin)
	layer.add_child(captions)
	var copy := VBoxContainer.new()
	copy.add_theme_constant_override("separation", 4)
	captions.add_child(copy)
	caption_name = _hud_label("", 18, Color("#9fe7e1"))
	caption_line = _hud_label("", 28, Color("#fff5ed"))
	caption_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	copy.add_child(caption_name)
	copy.add_child(caption_line)
	captions.hide()

func _present_caption(seat: int, line: String) -> void:
	var next_signature := str(seat) + ":" + line
	if next_signature == caption_signature:
		return
	caption_signature = next_signature
	if seat < 0:
		captions.hide()
		return
	caption_name.text = "%s   /   %s" % [NAMES[seat], TableTalk.ROLES[seat]]
	caption_name.add_theme_color_override("font_color", Color(TablePlayer.SIGNALS[seat]))
	caption_line.text = line
	captions.show()

# Use fixed broadcast aliases, not free text from the game, models, or feed.
# Only hand/street/pot/seat metadata goes into the graphics; never card ranks.
func _update_scorebug(shot: String, fresh: bool) -> void:
	var shot_text := str({"wide":"TABLE CAM", "board":"BOARD CAM", "showdown":"SHOWDOWN CAM"}.get(shot, "TABLE CAM"))
	if shot == "wager" and splash_actor >= 0:
		shot_text = "CHIP CAM   /   " + NAMES[splash_actor]
	if shot.begins_with("pocket"):
		shot_text = "POCKET CAM   /   " + NAMES[int(shot.trim_prefix("pocket"))]
	var score := "FEED PAUSED"
	var payout := ""
	if fresh:
		var hand := _display_count(state.get("hand_number"))
		var phase := str(state.get("stage", "")).to_lower()
		var street: String = {"pre-flop":"PRE-FLOP", "flop":"FLOP", "turn":"TURN", "river":"RIVER", "showdown":"SHOWDOWN"}.get(phase, "")
		score = "WAITING FOR NEXT HAND"
		if not hand.is_empty() and hand != "0" and not street.is_empty():
			score = "HAND %s   /   %s" % [hand, street]
			var pot := _display_count(state.get("pot"))
			# The game zeroes its pot after payout; don't label that as the showdown pot.
			if not pot.is_empty() and (phase != "showdown" or pot != "0"):
				shot_text += "   /   POT %s" % pot
			if shot == "showdown" and phase == "showdown" and pot == "0" and state.get("next_to_act") == null:
				payout = _confirmed_showdown()
				if not payout.is_empty():
					shot_text = payout
	var next_signature := score + "\n" + shot_text
	if score_signature != next_signature:
		score_signature = next_signature
		score_line.text = score
		shot_line.text = shot_text
		shot_line.add_theme_color_override("font_color", Color("#ffdc94") if not payout.is_empty() else Color("#becbd7"))
		shot_line.add_theme_font_size_override("font_size", 26 if not payout.is_empty() else 21)

func _confirmed_showdown() -> String:
	var presentation: Variant = state.get("presentation")
	var recap: Variant = presentation.get("recap") if presentation is Dictionary else null
	if not recap is Dictionary or recap.get("visible") != true:
		return ""
	var amount := _display_count(recap.get("amount"))
	var winners: Variant = recap.get("winners")
	var players: Variant = state.get("players")
	if amount.is_empty() or amount == "0" or not winners is Array or not players is Array:
		return ""
	if winners.is_empty() or winners.size() > NAMES.size():
		return ""
	var seats := {}
	for entry in winners:
		var id: Variant = entry.get("id") if entry is Dictionary else null
		if not id is String or id.is_empty():
			return ""
		var seat := -1
		for i in range(mini(NAMES.size(), players.size())):
			var player: Variant = players[i]
			if player is Dictionary and player.get("id") == id:
				if seat >= 0 or player.get("folded", false) or player.get("eliminated", false):
					return ""
				seat = i
		if seat < 0 or seats.has(seat):
			return ""
		var player: Dictionary = players[seat]
		seats[seat] = _seat_award(player.get("action"))
	var names := PackedStringArray()
	var paid := PackedStringArray()
	var sum := 0
	for seat in range(NAMES.size()):
		if seats.has(seat):
			names.append(NAMES[seat])
			var award: int = seats[seat]
			if award > 0:
				paid.append("%s %d" % [NAMES[seat], award])
				sum += award
	if names.size() == 1:
		return "%s WINS   /   %s CHIPS" % [names[0], amount]
	# Use the per-seat receipt only when every amount is present and their
	# sum matches the confirmed award. Keep the wide-layout fallback.
	if names.size() == 2 and paid.size() == 2 and sum == amount.to_int():
		return "%s CHIPS" % "   /   ".join(paid)
	return "%s   /   %s TOTAL PAID" % [" + ".join(names), amount]

func _seat_award(action: Variant) -> int:
	if not action is String or not action.begins_with("Won "):
		return 0
	var count: String = action.trim_prefix("Won ")
	if count.length() > 6 or not count.is_valid_int():
		return 0
	var award := count.to_int()
	return award if award > 0 and str(award) == count else 0

func _display_count(raw: Variant) -> String:
	# Match the JSON integer representation without truncating bad/negative input.
	if not (raw is int or raw is float) or not is_finite(float(raw)):
		return ""
	if raw < 0 or raw > 999999999 or floor(float(raw)) != raw:
		return ""
	return str(int(raw))

func _card_text(value: Variant) -> String:
	if not value is Dictionary:
		return ""
	var raw: Variant = value.get("rank")
	var rank := str(raw)
	if raw is float and raw == floor(raw):
		rank = str(int(raw))
	var glyphs := {"spades":"♠","hearts":"♥","clubs":"♣","diamonds":"♦"}
	var suit := str(value.get("suit", ""))
	if not glyphs.has(suit) or not rank.is_valid_int() or int(rank) not in range(2,15):
		return ""
	return str({"11":"J","12":"Q","13":"K","14":"A"}.get(rank,rank)) + glyphs[suit]

func _cam(key: String, pos: Vector3, target: Vector3, fov: float) -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = pos
	cam.look_at(target)
	cam.fov = fov
	cameras[key] = cam

func _mat(tone: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tone
	m.roughness = 0.72
	return m

func _mesh(shape: Mesh, pos: Vector3, material: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = shape
	item.material_override = material
	add_child(item)
	item.position = pos
	return item

func _box(pos: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return _mesh(shape,pos,material)

# Symbolic stacks use bounded bands; the game engine still owns chip totals.
func _apply_stack(seat: int, chips: Variant) -> void:
	var count := clampi(ceili(float(chips) / 175.0), 0, 8) if chips is int or chips is float else 0
	stacks[seat].visible_instance_count = count

func _build_stack(pos: Vector3, tone: Color) -> void:
	var token := CylinderMesh.new()
	token.top_radius = 0.043
	token.bottom_radius = 0.043
	token.height = 0.009
	token.radial_segments = 16
	var material := ShaderMaterial.new()
	material.shader = preload("res://stack_chip.gdshader")
	material.set_shader_parameter("clay", tone.darkened(0.31))
	token.material = material
	var stack := MultiMesh.new()
	stack.transform_format = MultiMesh.TRANSFORM_3D
	stack.mesh = token
	stack.instance_count = 8
	for i in range(stack.instance_count):
		var rotation := Basis(Vector3.UP, i * 0.31)
		stack.set_instance_transform(i, Transform3D(rotation, Vector3.UP * (0.005 + i * 0.01)))
	stack.visible_instance_count = 0
	var holder := MultiMeshInstance3D.new()
	holder.multimesh = stack
	holder.position = pos
	add_child(holder)
	stacks.append(stack)

func _card_material(edge: Color, panel: Color, sealed: bool = false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = HoloCard
	material.set_shader_parameter("edge_tone", edge)
	material.set_shader_parameter("panel_tone", panel)
	material.set_shader_parameter("sealed", sealed)
	return material

func _glyph(parent: Node3D, child_name: String, pos: Vector3, scale_factor: float) -> Label3D:
	var glyph := Label3D.new()
	glyph.name = child_name
	parent.add_child(glyph)
	glyph.position = pos
	glyph.rotation_degrees.x = -90
	glyph.font_size = 96
	glyph.pixel_size = scale_factor
	glyph.outline_size = 5
	glyph.outline_modulate = Color("#071221")
	glyph.visible = false
	return glyph

func _build_suit_textures() -> void:
	for symbol in SUIT_PATHS:
		var path: String = SUIT_PATHS[symbol]
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="192" height="192" viewBox="0 0 100 100">' \
			+ '<path d="%s" fill="#fff" fill-opacity=".24" stroke="#fff" stroke-opacity=".29" stroke-width="8" stroke-linejoin="round"/>' % path \
			+ '<path d="%s" fill="none" stroke="#fff" stroke-width="2.8" stroke-linejoin="round"/></svg>' % path
		var pixels := Image.new()
		var status := pixels.load_svg_from_string(svg)
		if status != OK:
			push_error("Failed to rasterize Rainline suit icon: " + symbol)
			continue
		suit_textures[symbol] = ImageTexture.create_from_image(pixels)

func _card(pos: Vector3) -> Label3D:
	var card := _mesh(card_plane, pos + Vector3(0,0.006,0), back_material)
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.visible = false
	card.set_meta("landing", card.position)
	var suit := Sprite3D.new()
	suit.name = "Suit"
	suit.position = Vector3(0,0.003,0.025)
	suit.rotation_degrees.x = -90
	suit.pixel_size = 0.00076
	suit.visible = false
	card.add_child(suit)
	return _glyph(card, "Rank", Vector3(-0.049,0.004,-0.084), 0.00070)

func _pose_dealt_card(rank: Label3D, flight: float) -> void:
	var card: MeshInstance3D = rank.get_parent()
	var landing: Vector3 = card.get_meta("landing")
	if flight >= 1.0:
		if card.position != landing:
			card.position = landing
			card.rotation = Vector3.ZERO
		return
	var t := clampf(flight, 0.0, 1.0)
	var slide := smoothstep(0.0, 1.0, t)
	card.position = DEAL_ORIGIN.lerp(landing, slide) + Vector3.UP * (0.13 * sin(PI * t))
	card.rotation = Vector3(-0.26 * sin(PI * t), (landing.x - DEAL_ORIGIN.x) * 0.25 * sin(PI * t), 0.07 * sin(TAU * t))

func _write_card(rank: Label3D, value: Variant) -> void:
	var card_text := _card_text(value)
	var suit: Sprite3D = rank.get_parent().get_node("Suit")
	var symbol := card_text.right(1)
	rank.text = card_text.left(maxi(0,card_text.length()-1))
	suit.texture = suit_textures.get(symbol)
	var is_hot := symbol == "♥" or symbol == "♦"
	rank.modulate = HOT_INK if is_hot else COOL_INK
	suit.modulate = rank.modulate

func _present_card(rank: Label3D, show_card: bool, show_face: bool) -> void:
	var card: MeshInstance3D = rank.get_parent()
	var suit: Sprite3D = card.get_node("Suit")
	var seen := show_card and not rank.text.is_empty()
	var revealed := seen and show_face
	card.visible = seen
	rank.visible = revealed
	suit.visible = revealed
	var material := back_material
	if revealed:
		material = hot_face if rank.modulate == HOT_INK else cool_face
	if card.material_override != material:
		card.material_override = material

func _apply_rtx_effects(environment: Environment) -> void:
	# Keep bloom on overbright fixtures and leave the table graphics and canvas crisp.
	environment.glow_enabled = true
	environment.glow_intensity = 0.44
	environment.glow_strength = 0.72
	environment.glow_bloom = 0.0
	environment.glow_hdr_threshold = 1.16
	environment.glow_hdr_scale = 1.0
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	environment.ssao_enabled = true
	environment.ssao_radius = 0.78
	environment.ssao_intensity = 1.13
	environment.ssao_power = 1.40
	# No SSR, volumetric fog, SDFGI or additional shadow maps in this preset.

func _build_room() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#0b1424")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#a7bddc")
	environment.ambient_light_energy = 0.72
	if "--rtx-effects" in OS.get_cmdline_user_args():
		if RenderingServer.get_current_rendering_method() == "forward_plus":
			_apply_rtx_effects(environment)
			print("RAINLINE RENDER: Forward+ cinematic effects active")
		else:
			print("RAINLINE RENDER: cinematic effects off (Forward+ unavailable)")
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var cyan := _lit_trim("#62bebd", "#2c959b")
	_build_club(cyan)
	var key := SpotLight3D.new()
	add_child(key)
	key.position = Vector3(-0.8,4.2,1.1)
	key.look_at(Vector3(0,0.4,0))
	key.light_color = Color("#ffddbb")
	key.light_energy = 1.65
	key.spot_range = 8.0
	key.spot_angle = 47.0
	key.shadow_enabled = true
	for x in [-2.7, 2.7]:
		var light := OmniLight3D.new()
		add_child(light)
		light.position = Vector3(x,3.3,0.55)
		light.light_energy = 2.4
		light.light_color = Color("#8cdddf") if x < 0 else Color("#df94ae")
		light.omni_range = 9
	var rim := CylinderMesh.new()
	rim.height = 0.16
	rim.radial_segments = 96
	_mesh(rim,Vector3(0,0.765,0),_mat(Color("#242a30"))).scale = Vector3(5.6,1,3.04)
	var upholstery := preload("res://surface_finish.gd").apply(_mat(Color.WHITE), "rubber")
	upholstery.vertex_color_use_as_albedo = true
	upholstery.vertex_color_is_srgb = true
	upholstery.roughness = 0.62
	_mesh(preload("res://table_armrest.gd").build(), Vector3.ZERO, upholstery)
	var rim_strip := CylinderMesh.new()
	rim_strip.height = 0.047
	rim_strip.radial_segments = 96
	rim_strip.cap_top = false
	rim_strip.cap_bottom = false
	var rim_light := ShaderMaterial.new()
	rim_light.shader = RailShader
	var light_strip := _mesh(rim_strip,Vector3(0,0.823,0),rim_light)
	light_strip.scale = Vector3(5.628,1,3.068)
	light_strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var metal := _mat(Color("#383c48"))
	metal.metallic = 0.28
	var bronze := _mat(Color("#9b7655"))
	for x in [-1.25,1.25]:
		_box(Vector3(x,0.34,0),Vector3(0.27,0.68,0.36),metal)
		_box(Vector3(x,0.045,0),Vector3(0.68,0.09,0.68),metal)
		_box(Vector3(x,0.58,0),Vector3(0.30,0.08,0.40),bronze)
	_box(Vector3(0,0.39,0),Vector3(2.35,0.115,0.15),metal)
	var felt := CylinderMesh.new()
	felt.height = 0.038
	table_surface = ShaderMaterial.new()
	table_surface.shader = TableShader
	felt.radial_segments = 96
	_mesh(felt,Vector3(0,0.91,0),table_surface).scale = Vector3(5.24,1,2.69)
	_build_dealer()
	for i in range(5):
		board.append(_card(Vector3((i-2)*0.27,0.946,0)))
	for i in range(4):
		var seat: Vector3 = SEATS[i]
		var actor := TablePlayer.new()
		actor.name = NAMES[i].capitalize()
		add_child(actor)
		actor.position = seat * 0.84
		actor.look_at(Vector3.ZERO)
		actor.build(i)
		cast_players.append(actor)
		var spot := seat*0.48
		var side := signf(seat.x * seat.z)
		var start := actor.to_global(Vector3(side*0.235,0.937,-0.564))
		var ellipse := Vector2(start.x/2.62,start.z/1.345)
		if ellipse.length() > 0.94:
			start.x *= 0.94/ellipse.length()
			start.z *= 0.94/ellipse.length()
		_build_stack(start,COLORS[i])
		chip_positions.append(start - actor.basis.z * 0.092 + Vector3(0,0.001,0))
		pockets.append([_card(spot+Vector3(-0.12,0.945,0)),_card(spot+Vector3(0.12,0.945,0))])

func _build_dealer() -> void:
	# Croupier built into the far rail. The deck's mouth is the card flight origin.
	var shell := preload("res://surface_finish.gd").apply(_mat(Color("#4b4652")),"metal")
	shell.metallic = 0.65
	shell.roughness = 0.48
	var amber := _lit_trim("#a48c6b", "#b46938")
	amber.emission_energy_multiplier = 0.25
	var dark := preload("res://surface_finish.gd").apply(_mat(Color("#1a1b2a")),"rubber")
	dark.roughness = 0.88
	_box(Vector3(0,0.48,-1.69), Vector3(0.62,0.92,0.43), dark)
	_mesh(Machined.chamfered(Vector3(0.54,0.52,0.34),0.053),Vector3(0,1.13,-1.69),shell)
	_mesh(Machined.chamfered(Vector3(0.44,0.16,0.11),0.021),Vector3(0,1.10,-1.486),dark)
	for rib in range(5):
		_box(Vector3(-0.144+rib*0.072,1.11,-1.426),Vector3(0.022,0.071,0.012),shell)
	_box(Vector3(0,1.27,-1.503), Vector3(0.31,0.041,0.045), amber)
	dealer_head = Node3D.new()
	add_child(dealer_head)
	dealer_head.position = Vector3(0,1.60,-1.69)
	var brow := _mesh(Machined.chamfered(Vector3(0.47,0.052,0.35),0.015),Vector3(0,0.105,0.016),shell)
	brow.reparent(dealer_head,false)
	for side in [-1.0,1.0]:
		var cheek := _mesh(Machined.chamfered(Vector3(0.056,0.115,0.12),0.012),Vector3(side*0.196,-0.075,0.106),dark)
		cheek.reparent(dealer_head,false)
	var head := _mesh(Machined.chamfered(Vector3(0.43,0.26,0.32),0.038),Vector3.ZERO,shell)
	head.reparent(dealer_head, false)
	var face := _mesh(Machined.chamfered(Vector3(0.367,0.122,0.029),0.009),Vector3(0,-0.01,0.168),dark)
	face.reparent(dealer_head, false)
	for x in [-0.10, 0.10]:
		var optic := _box(Vector3(x,0,0.19),Vector3(0.106,0.025,0.018),amber)
		optic.reparent(dealer_head, false)
	for x in [-0.27, 0.27]:
		_box(Vector3(x,1.66,-1.69), Vector3(0.055,0.27,0.064), dark)
	_box(Vector3(0,1.067,-1.228), Vector3(0.36,0.084,0.35), dark)
	_box(Vector3(0,1.101,-1.13), Vector3(0.27,0.017,0.11), amber)
	dealer_arm = Node3D.new()
	add_child(dealer_arm)
	dealer_arm.position = Vector3(0.265,1.32,-1.64)
	var link := _box(Vector3(0.022,-0.029,0.235),Vector3(0.092,0.087,0.43),shell)
	link.reparent(dealer_arm, false)
	var claw := _box(Vector3(-0.096,-0.043,0.43),Vector3(0.25,0.045,0.087),shell)
	claw.reparent(dealer_arm, false)
	for x in [-0.20, -0.10]:
		var tip := _box(Vector3(x,-0.065,0.47),Vector3(0.043,0.048,0.085),amber)
		tip.reparent(dealer_arm, false)

func _pose_dealer(motion: float) -> void:
	dealer_arm.rotation.x = 0.24 * motion
	dealer_arm.rotation.y = -0.16 * motion
	dealer_head.rotation.x = -0.13 * motion

func _lit_trim(tone: String, glow: String) -> StandardMaterial3D:
	var material := _mat(Color(tone))
	material.emission_enabled = true
	material.emission = Color(glow)
	return material

func _build_club(cyan: StandardMaterial3D) -> void:
	var deck_mat := _mat(Color("#1d2029"))
	deck_mat.roughness = 0.53
	var wall := _mat(Color("#20232f"))
	var recessed := _mat(Color("#0f1825"))
	var rail := _mat(Color("#383544"))
	var brass := _mat(Color("#835d47"))
	var magenta := _lit_trim("#ba648e", "#922b64")
	var amber := _lit_trim("#dfb271", "#78441d")
	_box(Vector3(0,-0.09,0),Vector3(18,0.18,16),deck_mat)
	_box(Vector3(0,2.2,-3.73),Vector3(14,4.4,0.22),wall)
	_box(Vector3(0,0.45,-3.53),Vector3(14,0.88,0.15),recessed)
	_box(Vector3(0,3.76,-3.39),Vector3(14,0.14,0.14),rail)
	for x in [-6.7, -1.8, 1.8, 6.7]:
		_box(Vector3(x,2.1,-3.38),Vector3(0.15,2.57,0.26),rail)
		_box(Vector3(x,1.94,-3.22),Vector3(0.021,1.91,0.018),cyan if x < 0 else magenta)
	for x in [-4.25, 4.25]:
		var glass := ShaderMaterial.new()
		glass.shader = NightWindow
		glass.set_shader_parameter("district_offset", 0.71 if x > 0 else 0.0)
		var opening := QuadMesh.new()
		opening.size = Vector2(4.79, 2.04)
		_mesh(opening,Vector3(x,2.21,-3.49),glass)
		for y in [1.16, 3.27]:
			_box(Vector3(x,y,-3.37),Vector3(4.86,0.10,0.24),rail)
		for offset in [-1.57,0,1.57]:
			_box(Vector3(x+offset,2.21,-3.39),Vector3(0.065,2.05,0.23),rail)
		# A ventilation channel under each window, and light catching the sill.
		_box(Vector3(x,0.86,-3.39),Vector3(4.8,0.15,0.22),wall)
		_box(Vector3(x,0.92,-3.265),Vector3(4.70,0.018,0.01),cyan if x < 0 else magenta)
		for vent in range(16):
			_box(Vector3(x-1.7+vent*0.224,0.61,-3.435),Vector3(0.14,0.085,0.023),rail)
	_box(Vector3(0,2.54,-3.46),Vector3(3.43,1.28,0.18),recessed)
	_build_rainline_gold_frame()
	_box(Vector3(0,3.115,-3.346),Vector3(2.0,0.018,0.024),magenta)
	_build_rainline_wordmark()
	_wall_sign("AFTER HOURS   /   CARD ROOM 04",2.25,33,Color("#f9c491"), Vector3(0,0,-3.33))
	_wall_sign("SERVICE   /   04",1.18,30,Color("#f3b88d"), Vector3(0,0,-3.43))
	# Raised seams and a recessed access plate break up the floor near the lens.
	var seam := _mat(Color("#303643"))
	for z in [2.52, 3.46]:
		_box(Vector3(0,0.003,z),Vector3(7.65,0.008,0.015),seam)
	_box(Vector3(-1.13,0.006,3.03),Vector3(0.91,0.014,0.51),recessed)
	for x in [-1.52,-0.74]:
		_box(Vector3(x,0.016,3.03),Vector3(0.029,0.009,0.46),brass)
	for rib in range(5):
		_box(Vector3(-1.13,0.016,2.88+rib*0.073),Vector3(0.48,0.01,0.018),seam)
	# Low perimeter fixtures keep the walkway framed without coloring the cards.
	for x in [-4.4,4.4]:
		var hue := cyan if x < 0 else magenta
		_box(Vector3(x,0.015,-0.3),Vector3(0.085,0.035,5.7),rail)
		for j in range(6):
			_box(Vector3(x,0.036,-2.72+float(j)*0.92),Vector3(0.035,0.008,0.60),hue)
		var spill := OmniLight3D.new()
		add_child(spill)
		spill.position = Vector3(x,0.44,-2.94)
		spill.light_color = Color("#4bc6c6") if x < 0 else Color("#d95498")
		spill.light_energy = 1.9
		spill.omni_range = 2.4
		# A compact hardwired intercom on each upright, with a steady status light.
		var service_x := signf(x) * 1.56
		_box(Vector3(service_x,1.45,-3.52),Vector3(0.20,0.32,0.15),rail)
		for slot in range(3):
			_box(Vector3(service_x,1.49+slot*0.023,-3.438),Vector3(0.13,0.008,0.014),recessed)
		_box(Vector3(service_x,1.361,-3.435),Vector3(0.032,0.021,0.018),amber)

func _build_rainline_gold_frame() -> void:
	# Restrict the bright trim to the sign; it should not light the table.
	var gold := _mat(Color("#e5b968"))
	gold.metallic = 0.78
	gold.roughness = 0.25
	gold.emission_enabled = true
	gold.emission = Color("#c08730")
	gold.emission_energy_multiplier = 0.20
	var rail_shape := Machined.chamfered(Vector3(3.38, 0.049, 0.043), 0.011)
	var cap_shape := Machined.chamfered(Vector3(0.048, 0.135, 0.043), 0.01)
	for y in [1.93, 3.17]:
		var trim := _mesh(rail_shape, Vector3(0, y, -3.345), gold)
		trim.name = "RainlineGoldSill" if y < 2.0 else "RainlineGoldHeader"
		trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for x in [-1.66, 1.66]:
			var cap := _mesh(cap_shape, Vector3(x, y + (0.089 if y < 2.0 else -0.089), -3.345), gold)
			cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_rainline_wordmark() -> void:
	# Outlined lettering, so the room's identity is identical on every host.
	# This uses no light, glow pass or extra camera.
	var artwork := preload("res://rainline_wordmark.gd").texture()
	if artwork == null:
		return
	var plate := QuadMesh.new()
	plate.size = Vector2(3.23, 3.23 / 6.0)
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ink.albedo_texture = artwork
	var wordmark := _mesh(plate, Vector3(0, 2.73, -3.326), ink)
	wordmark.name = "RainlineWordmark"
	wordmark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _wall_sign(words: String, y: float, size: int, tone: Color, at: Vector3) -> void:
	var sign_text := Label3D.new()
	sign_text.text = words
	sign_text.font_size = size
	sign_text.pixel_size = 0.0038
	sign_text.modulate = tone
	sign_text.outline_size = 0
	add_child(sign_text)
	sign_text.position = at + Vector3(0,y,0)

func _fixture() -> Dictionary:
	var players := []
	for i in range(4):
		players.append({"id":"fixture-%d" % i,"name":NAMES[i],"chips":1000-i*175,"hole_cards":[{"rank":14-i,"suit":"spades"},{"rank":[8,10,6,5][i],"suit":"diamonds"}]})
	return {"hand_number":1,"players":players,"next_to_act":0,"pot":150,"stage":"Pre-Flop","community_cards":[]}

func _smoke() -> void:
	RecordingTelemetry.smoke()
	NativeCasinoAudio.smoke()
	var profile := Environment.new()
	_apply_rtx_effects(profile)
	assert(profile.glow_enabled and profile.glow_hdr_threshold > 1.0 and profile.glow_bloom == 0.0)
	assert(profile.ssao_enabled and not profile.ssr_enabled and not profile.volumetric_fog_enabled)
	var sign_mesh := get_node("RainlineWordmark") as MeshInstance3D
	var sign_texture := (sign_mesh.material_override as StandardMaterial3D).albedo_texture
	assert(sign_texture.get_size() == Vector2(1200, 200) and sign_texture.get_image().has_mipmaps())
	var sign_trim := get_node("RainlineGoldHeader") as MeshInstance3D
	var sign_gold := sign_trim.material_override as StandardMaterial3D
	assert(sign_gold.metallic > 0.7 and sign_gold.roughness < 0.3)
	assert(sign_trim.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	print("SIGN SMOKE PASS: mipmapped wordmark and polished gold trim")
	var mesh := Machined.chamfered(Vector3(0.43,0.26,0.32),0.038)
	var mesh_data := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = mesh_data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = mesh_data[Mesh.ARRAY_NORMAL]
	assert(points.size() == 180 and mesh.get_aabb().size.is_equal_approx(Vector3(0.43,0.26,0.32)))
	for i in range(0,points.size(),3):
		var winding := (points[i+1]-points[i]).cross(points[i+2]-points[i])
		assert(winding.length_squared() > 0.0 and winding.dot(normals[i]) < 0.0)
		assert(normals[i].dot((points[i]+points[i+1]+points[i+2])/3.0) > 0.0)
	print("CAST SMOKE PASS: chamfer bounds, solid faces, outward normals")
	var hood_data := Machined.hood().surface_get_arrays(0)
	var hood_points: PackedVector3Array = hood_data[Mesh.ARRAY_VERTEX]
	var hood_normals: PackedVector3Array = hood_data[Mesh.ARRAY_NORMAL]
	var hood_edges := {}
	for i in range(0,hood_points.size(),3):
		var winding := (hood_points[i+1]-hood_points[i]).cross(hood_points[i+2]-hood_points[i])
		assert(winding.length_squared() > 0.0 and winding.dot(hood_normals[i]) < 0.0)
		for j in range(3):
			var a := str(hood_points[i+j].snapped(Vector3.ONE*0.000001))
			var b := str(hood_points[i+(j+1)%3].snapped(Vector3.ONE*0.000001))
			var edge := a+":"+b if a < b else b+":"+a
			hood_edges[edge] = hood_edges.get(edge,0)+1
	for count in hood_edges.values():
		assert(count == 2)
	print("HOOD SMOKE PASS: closed manifold, nondegenerate faces, correct winding")
	casino_floor.smoke()
	venue.smoke()
	venue.verify_game_routes(casino_floor.solids)
	venue.gallery.smoke(venue.gallery_sconces)
	var gallery_furniture: Array[Rect2] = []
	gallery_furniture.append_array(casino_floor.solids)
	if "finish_footprints" in venue:
		gallery_furniture.append_array(venue.get("finish_footprints"))
	venue.gallery.verify_furniture_clearance(gallery_furniture)
	venue.masterplan.smoke(venue.walls,gallery_furniture)
	curator.smoke(gallery_furniture,venue.masterplan.furnishings)
	_side_smoke()
	_orbit_walk_smoke()
	_vega_walk_smoke()
	_rear_walk_smoke()
	_body_fit_smoke()
	lounge_zone.smoke()
	_lounge_smoke()
	_deal_smoke()
	_action_smoke()
	deals_enabled = false
	var game := _fixture()
	_apply(game,0)
	assert(cameras["wide"].current)
	assert(table_actor == 0 and table_surface.get_shader_parameter("acting_seat") == 0)
	assert(score_line.text == "HAND 1   /   PRE-FLOP" and shot_line.text == "TABLE CAM   /   POT 150")
	assert(pockets[0][0].get_parent().material_override == back_material)
	assert(stacks[0].visible_instance_count == 6)
	game["players"][0]["chips"] = 0
	_apply(game,50)
	assert(stacks[0].visible_instance_count == 0)
	_select(2500)
	assert(cameras["pocket0"].current and pockets[0][0].text == "A")
	assert(shot_line.text == "POCKET CAM   /   ATLAS   /   POT 150")
	assert(pockets[0][0].get_parent().material_override == cool_face)
	assert(pockets[0][1].get_parent().material_override == hot_face)
	assert(pockets[0][0].get_parent().get_node("Suit").texture == suit_textures["♠"])
	assert(pockets[0][0].get_parent().get_node("Suit").visible)
	assert(not pockets[1][0].get_parent().get_node("Suit").visible)
	assert(pockets[1][0].get_parent().material_override == back_material)
	game["next_to_act"] = 2
	_apply(game,2700)
	assert(cameras["wide"].current and not pockets[0][0].visible)
	_select(5000)
	assert(cameras["pocket2"].current and table_actor == 2)
	game["players"][2]["folded"] = true
	_apply(game, 5200)
	assert(table_actor == -1)
	game["players"][2]["folded"] = false
	game["stage"] = "Showdown"
	game["community_cards"] = [{"rank":3,"suit":"clubs"}]
	game["pot"] = 0
	_apply(game,7600)
	assert(cameras["showdown"].current and table_actor == -1)
	assert(shot_line.text == "SHOWDOWN CAM")
	assert(board[0].visible and board[0].get_parent().get_node("Suit").visible)
	game["next_to_act"] = null
	game["presentation"] = {"recap":{"visible":true,"winners":[{"id":"fixture-1","name":"OVERRIDE"}],"amount":450}}
	game["pot"] = 450
	_apply(game, 7610)
	assert(shot_line.text == "SHOWDOWN CAM   /   POT 450")
	game["pot"] = 0
	_apply(game, 7620)
	assert(shot_line.text == "VEGA WINS   /   450 CHIPS")
	game["presentation"]["recap"]["winners"].append({"id":"fixture-2"})
	_apply(game, 7630)
	assert(shot_line.text == "VEGA + NOVA   /   450 TOTAL PAID")
	game["players"][1]["action"] = "Won 300"
	game["players"][2]["action"] = "Won 150"
	_apply(game, 7631)
	assert(shot_line.text == "VEGA 300   /   NOVA 150 CHIPS")
	game["players"][2]["action"] = "Won 300"
	_apply(game, 7632)
	assert(shot_line.text == "VEGA + NOVA   /   450 TOTAL PAID")
	game["players"][2]["action"] = "Won +150"
	_apply(game, 7633)
	assert(shot_line.text == "VEGA + NOVA   /   450 TOTAL PAID")
	game["presentation"]["recap"]["winners"].append({"id":"fixture-2"})
	_apply(game, 7640)
	assert(shot_line.text == "SHOWDOWN CAM")
	game["presentation"]["recap"]["winners"] = [{"id":"fixture-0"}]
	_apply(game, 7650)
	assert(shot_line.text == "ATLAS WINS   /   450 CHIPS")
	game["players"][0]["folded"] = true
	_apply(game,7700)
	assert(not pockets[0][0].visible and pockets[2][0].visible)
	assert(shot_line.text == "SHOWDOWN CAM")
	assert(not pockets[0][0].get_parent().visible)
	game["players"][1]["eliminated"] = true
	_apply(game,7800)
	assert(not pockets[1][0].get_parent().visible)
	assert(not pockets[1][0].get_parent().get_node("Suit").visible)
	assert(_card_text(JSON.parse_string('{"rank":14,"suit":"spades"}')) == "A♠")
	live = true
	_select(10400)
	assert(cameras["wide"].current)
	assert(not pockets[2][0].get_parent().visible)
	assert(not pockets[2][0].get_parent().get_node("Suit").visible)
	assert(not board[0].get_parent().visible and not board[0].get_parent().get_node("Suit").visible)
	assert(table_actor == -1 and table_surface.get_shader_parameter("acting_seat") == -1)
	assert(score_line.text == "FEED PAUSED" and shot_line.text == "TABLE CAM")
	assert(_display_count(1200.0) == "1200" and _display_count(-5).is_empty())
	assert(_display_count(NAN).is_empty() and _display_count("125").is_empty())
	var sample := board[0]
	var pip: Sprite3D = sample.get_parent().get_node("Suit")
	assert(suit_textures.size() == 4)
	var expected := {"spades":"♠", "clubs":"♣", "hearts":"♥", "diamonds":"♦"}
	var marks := {}
	for card_suit in expected:
		for value in range(2,15):
			_write_card(sample, {"rank":value, "suit":card_suit})
			assert(pip.texture == suit_textures[expected[card_suit]])
			var mark: String = sample.text + expected[card_suit]
			assert(not marks.has(mark))
			marks[mark] = true
	assert(marks.size() == 52 and marks.has("10♥"))
	_write_card(sample, {"rank":2, "suit":"invalid"})
	_present_card(sample, true, true)
	assert(not sample.get_parent().visible and not sample.visible and not pip.visible and pip.texture == null)
	assert(cast_players.size() == 4)
	for i in range(4):
		assert(cast_players[i].profile == i)
		var actor: TablePlayer = cast_players[i]
		var direction := -actor.basis.z
		assert(direction.dot(-actor.position.normalized()) > 0.999)
		actor.update_pose(false, 0.0, 0.25)
		var resting := actor.torso.rotation.x
		actor.update_pose(true, 0.0, 0.25)
		assert(actor.pose_amount > 0.5 and actor.torso.rotation.x < resting)
		match i:
			0: assert(actor.right_forearm.rotation.x > 0.1 and actor.helmet.rotation.x < -0.22)
			1: assert(actor.left_forearm.rotation.y < -0.07 and actor.helmet.rotation.y > 0.12)
			2: assert(actor.left_forearm.rotation.z > 0.17 and actor.helmet.rotation.z < -0.12)
			3: assert(actor.right_forearm.rotation.x < -0.20 and actor.helmet.rotation.y < -0.12)
		actor.update_pose(false, 0.0, 0.25)
		assert(actor.pose_amount < 0.2)
	var demo := ChipCues.new()
	var wagers := {"hand_number":1,"event_sequence":5,"spectator_session":"first",
		"action_history":[{"seat":3,"action":"big_blind","amount":20}]}
	assert(demo.observe(wagers) == -1)
	wagers["action_history"].append({"seat":0,"action":"call","amount":20,"target":20})
	wagers["event_sequence"] = 6
	assert(demo.observe(wagers) == 0)
	assert(demo.observe(wagers) == -1)
	wagers["action_history"].append({"seat":1,"action":"check","amount":0,"target":20})
	wagers["event_sequence"] = 7
	assert(demo.observe(wagers) == -1)
	wagers["action_history"].append({"seat":2,"action":"raise","amount":100,"target":100})
	wagers["event_sequence"] = 8
	wagers["spectator_session"] = "replacement"
	assert(demo.observe(wagers) == -1)
	demo.reset()
	assert(demo.observe(wagers) == -1)
	for seat in range(4):
		var puppet: TablePlayer = cast_players[seat]
		assert(puppet.arms[-1]["digits"].size() == 5 and puppet.arms[1]["tips"].size() == 5)
		_start_chip_move(seat)
		puppet.transfer = 0.7
		puppet.apply_pose(0.0)
		assert(puppet.transfer_chip.visible)
		var arm: Dictionary = puppet.arms[puppet.transfer_side]
		var hand: Node3D = arm["hand"]
		assert(hand.global_position.distance_to(puppet.transfer_chip.global_position) < 0.20)
		var nib: Node3D = arm["tips"][1]
		assert(nib.rotation.x < -0.30)
		puppet.cancel_transfer()
		assert(not puppet.transfer_chip.visible)
	_clear_chip_moves()
	var pace := Director.new()
	assert(pace.can_start_wager(1000, 2800))
	assert(not pace.can_start_wager(3000, 2800))
	pace.after_wager(3950)
	assert(not pace.can_start_wager(5199, 2800))
	assert(pace.can_start_wager(5200, 2800))
	assert(ChipSplash.level("call", 600, 100, 20) == 0)
	assert(ChipSplash.level("raise", 20, 120, 20) == 0)
	assert(ChipSplash.level("bet", 45, 120, 20) == 3)
	assert(ChipSplash.level("raise", 120, 240, 20) == 5)
	assert(ChipSplash.level("all_in", 8, 120, 20) == 5)
	var two_raises := _fixture()
	two_raises.merge({"hand_number": 4, "event_sequence": 5, "blinds": {"big":20}, "pot":30,
		"action_history":[{"seat":2,"action":"big_blind","amount":20}]},true)
	live = false
	_apply(two_raises,11000)
	two_raises["action_history"].append({"seat":3,"action":"raise","amount":120,"target":120})
	two_raises["event_sequence"] = 6
	_apply(two_raises,11300)
	assert(splash_actor == 3 and cameras["wager"].current)
	two_raises["action_history"].append({"seat":0,"action":"raise","amount":280,"target":280})
	two_raises["event_sequence"] = 7
	_apply(two_raises,11600)
	assert(splash_actor == 3 and seen_transfer == 0 and cameras["wager"].current)
	_clear_chip_moves()
	var test_talk := TableTalk.new()
	test_talk.step(0, true, "1", "pre-flop", 0)
	test_talk.step(519, true, "1", "pre-flop", 0)
	assert(test_talk.speaker == -1)
	test_talk.step(520, true, "1", "pre-flop", 0)
	assert(test_talk.speaker == 0 and test_talk.line == TableTalk.LINES[0][0])
	test_talk.step(700, false, "1", "pre-flop", 0)
	assert(test_talk.speaker == -1 and test_talk.line.is_empty())
	test_talk.step(1000, true, "1", "pre-flop", 1)
	test_talk.step(1500, true, "1", "pre-flop", 2)
	test_talk.step(7610, true, "1", "pre-flop", 2)
	assert(test_talk.speaker == -1)
	test_talk.step(7720, true, "1", "pre-flop", 2)
	assert(test_talk.speaker == 2)
	test_talk.step(10720, true, "1", "pre-flop", 2)
	assert(test_talk.speaker == -1)
	test_talk.step(15200, true, "2", "flop", 0)
	test_talk.step(15800, true, "2", "flop", 0)
	assert(test_talk.line == TableTalk.LINES[0][1])
	test_talk.step(15900, true, "2", "turn", 1)
	assert(test_talk.speaker == -1)
	_physics_smoke()

func _physics_smoke() -> void:
	capturing = true
	live = false
	_apply(_fixture(),0)
	var smallest_gap := 10.0
	var smallest_chip_height := 10.0
	for seat in range(4):
		_start_chip_move(seat,5)
		var puppet := cast_players[seat]
		var observed_contact := false
		var observed_motion := false
		var previous := Vector3.ZERO
		for frame in range(174):
			await get_tree().physics_frame
			if frame <= 90:
				puppet.transfer = frame / 60.0
				puppet.apply_pose(frame / 60.0)
				for side in [-1,1]:
					smallest_gap = minf(smallest_gap,puppet.arm_clearance(side))
			if frame == 35:
				assert(splash.visible_chips() == 0)
			if frame == 85:
				_select(1400)
				assert(cameras["wager"].current and splash.visible_chips() == 5)
				assert(not pockets[seat][0].visible)
			for token in splash.chips:
				if token.visible:
					smallest_chip_height = minf(smallest_chip_height,token.position.y)
					assert(token.position.y > ChipSplash.TOP - 0.003, "seat %d frame %d chip %s at %s hits %d" % [seat,frame,token.name,token.position,splash.impacts])
					assert(absf(token.position.x) > 1.28)
					assert(Vector2(token.position.x/2.62,token.position.z/1.345).length() < 0.95)
			var lead := splash.chips[0]
			if lead.visible:
				if previous != Vector3.ZERO and previous.distance_to(lead.position) > 0.001:
					observed_motion = true
				previous = lead.position
			observed_contact = observed_contact or splash.impacts >= 5
		assert(observed_motion and observed_contact)
		for token in splash.chips:
			assert(token.linear_velocity.length() < 0.05, "Chip failed to settle: %s" % token.linear_velocity)
		assert(splash.settled and splash.amount == 0 and splash.visible_chips() == 5)
		_select(2800)
		assert(cameras["wide"].current and splash.visible_chips() == 5)
		_select(3400)
		assert(cameras["wide"].current and splash.visible_chips() == 5)
		var following := _fixture()
		match seat:
			0:
				following["stage"] = "Flop"
				_apply(following,3500)
			1:
				live = true
				_select(3500)
				live = false
			2:
				following["hand_number"] = 2
				_apply(following,3500)
			3:
				following["stage"] = "Showdown"
				_apply(following,3500)
		assert(splash.visible_chips() == 0 and not splash.settled)
		_clear_chip_moves()
		_apply(_fixture(),0)
	assert(smallest_gap >= 0.008, "Arm clearance: %.4f m" % smallest_gap)
	print("SMOKE: 52 rank/suit pairs, sealed backs, paced cuts, collision and stale-feed fallback")
	print("PHYSICS: four seats, five chips each; min arm clearance %.3f m; min chip center %.3f m" % [smallest_gap,smallest_chip_height])
	get_tree().quit()

func _aim_wager_cam(seat: int) -> void:
	var token := chip_positions[seat]
	var player := cast_players[seat]
	var side := signf(player.to_local(token).x)
	var view := token - player.basis.z * 0.61 + player.basis.x * (-0.54*side)
	var cam: Camera3D = cameras["wager"]
	cam.position = view + Vector3(0,0.63,0)
	cam.look_at(token+Vector3(0,0.015,0))

func _demo_splash(seat: int) -> void:
	_apply(_fixture(),0)
	_aim_wager_cam(seat)
	cameras["wager"].make_current()
	score_line.text = NAMES[seat] + "   /   CHIP SPLASH"
	shot_line.text = "HAND DETAIL   /   FIXTURE"
	captions.hide()
	splash_preview = seat
	preview_elapsed = 3.2

func _side_smoke() -> void:
	var sample := _fixture()
	sample["side_table"] = {"hand":1, "seat":0, "game":"blackjack", "note":"hit",
		"left":[{"rank":5,"suit":"hearts"}], "right":[{"rank":6,"suit":"clubs"}],
		"dealer_hole_hidden":true,"player_total":{"value":5,"soft":false},"dealer_up_total":{"value":6,"soft":false}}
	_apply(sample, 0)
	assert(not cameras["side_blackjack"].current)
	sample["stage"] = "Showdown"
	sample["next_to_act"] = null
	_apply(sample, 100)
	assert(cameras["side_blackjack"].current)
	assert(blackjack_cards[0][0].text == "5")
	assert(blackjack_cards[1][1].get_parent().visible and not blackjack_cards[1][1].visible)
	assert(blackjack_cards[1][1].text.is_empty() and blackjack_cards[1][1].get_parent().material_override == back_material)
	assert(blackjack_totals[1].text == "UP 6")
	# Even a malformed covered frame cannot paint a second dealer face.
	sample["side_table"]["right"].append({"rank":14,"suit":"spades"})
	_apply(sample, 300)
	assert(blackjack_cards[1][1].text.is_empty() and not blackjack_cards[1][1].visible)
	sample["side_table"].merge({"dealer_hole_hidden":false,"note":"right_card",
		"right":[{"rank":6,"suit":"clubs"},{"rank":14,"suit":"spades"}],
		"dealer_total":{"value":17,"soft":true}}, true)
	_apply(sample, 400)
	assert(blackjack_cards[1][1].visible and blackjack_cards[1][1].text == "A")
	assert(blackjack_totals[1].text == "SOFT 17" and shot_line.text == "DEALER REVEALS")
	sample["side_table"]["game"] = "baccarat"
	sample["side_table"]["note"] = "banker"
	_apply(sample, 700)
	assert(cameras["side_baccarat"].current and shot_line.text.begins_with("PICKS BANKER"))
	assert(baccarat_pick_rings[2].visible and not baccarat_pick_rings[0].visible)
	sample["side_table"].merge({"note":"left_card","pick":"banker","player_total":6,
		"left":[{"rank":2,"suit":"clubs"},{"rank":3,"suit":"diamonds"},{"rank":14,"suit":"spades"}]}, true)
	_apply(sample, 730)
	assert(shot_line.text == "PLAYER DRAWS THIRD" and baccarat_totals[0].text == "6" and baccarat_cards[0][2].visible)
	sample["side_table"].merge({"note":"loss","settled":true,"winning_side":"player","delta":-100}, true)
	_apply(sample, 760)
	assert(shot_line.text == "PLAYER WINS / PICK MISSED / -100 CHIPS" and baccarat_pick_rings[2].visible)
	assert(not blackjack_cards[1][1].get_parent().visible and not blackjack_totals[1].visible)
	sample["side_table"] = {"hand":1, "seat":0, "game":"slots", "note":"spin", "reels":[]}
	_apply(sample, 900)
	assert(cameras["side_slots"].current and shot_line.text == "AI CHOSE TO SPIN")
	assert(casino_floor.orbit_chase.size() == 9)
	_select(905)
	var crown: float = casino_floor.orbit_chase[7].emission_energy_multiplier
	assert(casino_floor.orbit_chase[6].emission_energy_multiplier > 1.5)
	_select(920)
	assert(casino_floor.orbit_chase[7].emission_energy_multiplier > crown)
	assert(casino_floor.orbit_pulse == 0.0)
	assert(not baccarat_cards[0][2].visible and not baccarat_pick_rings[2].visible)
	lounge.order_mode = true
	lounge.seat = 0
	lounge.served_at = 900
	_select(925)
	assert(not cameras["side_slots"].current and lounge_panel.visible)
	lounge.reset()
	rail_service.reset()
	_select(950)
	assert(cameras["side_slots"].current and not lounge_panel.visible)
	sample["side_table"]["reels"] = ["star"]
	_apply(sample, 1000)
	assert(casino_floor.orbit_reels[0].text == "✦")
	assert(casino_floor.orbit_locks == 1)
	sample["side_table"].merge({"note":"reel_stop","reels":["star","diamond"]}, true)
	_apply(sample, 1040)
	assert(shot_line.text == "REELS LOCKED 2 / 3")
	assert(casino_floor.orbit_lock_lamps[1].emission_energy_multiplier > 0.8)
	assert(casino_floor.orbit_lock_lamps[2].emission_energy_multiplier < 0.1)
	sample["side_table"].merge({"reels":["star","star","star"],"note":"win","seq":4,"settled":true,"delta":60}, true)
	_apply(sample, 1100)
	assert(shot_line.text == "TRIPLE MATCH / +60 CHIPS")
	assert(casino_floor.orbit_award.text == "+60 CHIPS")
	_select(1460)
	assert(casino_floor.orbit_pulse > 0.9 and casino_floor.orbit_spill.light_energy > 0.6)
	assert(casino_floor.orbit_chase[2].emission_energy_multiplier > 2.4)
	_apply(sample, 1500)
	assert(casino_floor.orbit_flash_since == 1100)
	_select(2180)
	assert(casino_floor.orbit_pulse > 0.9)
	_select(2541)
	assert(casino_floor.orbit_pulse == 0.0)
	sample["side_table"].merge({"note":"loss", "delta":-10, "reels":["star","diamond","prism"]}, true)
	_apply(sample, 2600)
	assert(casino_floor.orbit_pulse == 0.0 and casino_floor.orbit_status.text == "RESULT")
	assert(casino_floor.orbit_award.text == "-10 CHIPS")
	assert(is_equal_approx(casino_floor.orbit_chase[2].emission_energy_multiplier, 0.14))
	sample["side_table"].merge({"note":"win","delta":60}, true)
	_apply(sample, 2700)
	assert(shot_line.text == "RESULT UNAVAILABLE" and casino_floor.orbit_pulse == 0.0)
	assert(casino_floor.orbit_award.text == "OR-01   •   RAINLINE")
	live = true
	_select(5200)
	assert(cameras["wide"].current and not baccarat_totals[0].visible)
	assert(casino_floor.orbit_status.text == "STANDBY" and casino_floor.orbit_reels[0].text == "◇")
	assert(casino_floor.orbit_pulse == 0.0 and casino_floor.orbit_spill.light_energy < 0.2)
	assert(is_equal_approx(casino_floor.orbit_chase[2].emission_energy_multiplier, 0.14))
	live = false
	sample["side_table"].merge({"note":"win","delta":60,"reels":["star","star","star"]}, true)
	_apply(sample, 5400)
	assert(casino_floor.orbit_pulse == 0.0 and casino_floor.orbit_flash_since < 0)
	sample["side_table"] = {"hand":1, "seat":0, "opponent":1, "actor":1, "game":"liars_dice",
		"note":"called", "bid":[2,5], "rolls":[[1,5,2],[5,3,2]]}
	_apply(sample, 5500)
	assert(cameras["side_liars_dice"].current and shot_line.text.begins_with("VEGA CALLS"))
	assert(not dice_booth.dice[0].visible)
	sample["side_table"].merge({"note":"reveal","bidder":0,"winner":0,"found":2,"settled":true}, true)
	_apply(sample, 5700)
	assert(shot_line.text == "ATLAS WINS / BID HOLDS / 2 FOUND")
	assert(dice_booth.dice[0].visible and dice_booth.shown[1] == 5 and dice_booth.pips[1][3].visible)
	assert(dice_booth.matches[1].visible and dice_booth.matches[3].visible and not dice_booth.matches[0].visible)
	assert(dice_booth.placards[0].text == "ATLAS" and dice_booth.placards[1].text == "VEGA")
	sample["side_table"]["found"] = 3
	_apply(sample, 5750)
	assert(shot_line.text == "RESULT UNAVAILABLE" and not dice_booth.dice[0].visible and not dice_booth.matches[1].visible)
	sample["side_table"].merge({"bid":[3,5],"found":2,"winner":1}, true)
	_apply(sample, 5800)
	assert(shot_line.text == "VEGA WINS / BLUFF CAUGHT / 2 FOUND" and dice_booth.dice[0].visible)
	live = true
	_select(8500)
	assert(cameras["wide"].current and not dice_booth.dice[0].visible and not dice_booth.matches[1].visible)
	live = false
	sample["side_table"] = {"hand":1, "seat":0, "game":"roulette", "note":"spin",
		"pick":"red", "number":32, "settled":false}
	_apply(sample, 8600)
	assert(cameras["side_roulette"].current and roulette.landed == -1 and roulette.result.text.is_empty())
	var before: Vector3 = roulette.ball.position
	_select(8900)
	assert(roulette.ball.position.distance_to(before) > 0.05)
	sample["side_table"].merge({"note":"win","color":"red","delta":10,"settled":true}, true)
	# Round-trip JSON numbers, which arrive in Godot as floats on HTTP.
	var wire: Dictionary = JSON.parse_string(JSON.stringify(sample))
	_apply(wire, 9100)
	assert(roulette.landed == -1 and shot_line.text == "BALL SETTLING")
	_select(10350)
	assert(roulette.landed == 32 and roulette.ball.visible and shot_line.text == "32 / RED / WIN / +10 CHIPS")
	# A replacement backend can have the same hand and seat IDs. If it
	# first reports a settled roll, the previous spin must not reject it.
	var replacement := wire.duplicate(true)
	replacement["spectator_session"] = "replacement-wheel"
	replacement["side_table"].merge({"number":0,"color":"green","note":"loss","delta":-10}, true)
	_apply(replacement, 10400)
	assert(roulette.landed == 0 and roulette.ball.visible and shot_line.text == "0 / GREEN / LOSS / -10 CHIPS",
		"replacement backend inherited the old roulette capture")
	preload("res://roulette_ball_motion.gd").smoke()
	live = true
	_select(feed_ms + 2600)
	assert(cameras["wide"].current and not roulette.ball.visible and roulette.result.text.is_empty())
	live = false
	sample["side_table"] = {"hand":1,"seat":0,"game":"craps","note":"roll","pick":"pass_line","point":6,"dice":[3,3],"settled":false}
	_apply(sample, 11800)
	assert(cameras["side_craps"].current and dice_pit.shutter.visible and dice_pit.shown == [0,0,0])
	sample["side_table"].merge({"note":"win","total":6,"delta":10,"settled":true}, true)
	var dice_wire: Dictionary = JSON.parse_string(JSON.stringify(sample))
	_apply(dice_wire, 12000)
	assert(dice_pit.shown == [3,3,0] and not dice_pit.shutter.visible and shot_line.text == "6 / WIN / +10 CHIPS")
	var q := Quaternion(Vector3.BACK,Vector3.UP)
	var launch := [[-0.76,1.25,-0.11,0,0,0,1],[-0.76,1.25,0.11,0,0,0,1]]
	var landing := [[0.65,0.9985,-0.18,q.x,q.y,q.z,q.w],[0.31,0.9985,0.28,q.x,q.y,q.z,q.w]]
	sample["side_table"] = {"hand":1,"seat":0,"game":"craps","note":"roll","pick":"pass_line",
		"point":6,"motion":{"frames":[launch,landing],"step_ms":1000.0/30.0},"settled":false}
	_apply(sample,12010)
	assert(cameras["side_craps"].current and not dice_pit.shutter.visible and dice_pit.dice[0].visible)
	assert(dice_pit.dice[0].position.distance_to(Vector3(-0.76,1.25,-0.11)) < 0.001)
	_select(12050)
	assert(dice_pit.dice[0].position.distance_to(Vector3(0.65,0.9985,-0.18)) < 0.001)
	sample["side_table"] = {"hand":1,"seat":0,"game":"craps","note":"win","pick":"pass_line",
		"point":6,"dice":[3,3],"total":6,"delta":10,"resting_poses":landing,"settled":true}
	_apply(sample,12100)
	assert(shot_line.text == "6 / WIN / +10 CHIPS")
	assert((dice_pit.dice[0].basis*Vector3.BACK).dot(Vector3.UP) > 0.99)
	sample["side_table"].merge({"dice":[2,4]},true)
	_apply(sample,12110)
	assert(shot_line.text == "RESULT UNAVAILABLE" and not dice_pit.dice[0].visible)
	print("PHYSICAL DICE REPLAY SMOKE PASS: visible launch, recorded pose, correct pip, mismatched face rejected")
	sample["side_table"] = {"hand":1,"seat":0,"game":"sic_bo","note":"loss","pick":"big","dice":[4,4,4],"total":12,"delta":-10,"settled":true}
	_apply(sample, 12200)
	assert(cameras["side_sic_bo"].current and dice_pit.shown == [4,4,4])
	live = true
	_select(15000)
	assert(cameras["wide"].current and dice_pit.shown == [0,0,0] and not dice_pit.shutter.visible)
	live = false
	state = {}
	deal = DealTimeline.new()
	director = Director.new()
	print("SIDE TABLE SMOKE PASS: active hand protected, payout pulses bounded, stale cues cleared")

func _body_fit_smoke() -> void:
	var widths := []
	for player in cast_players:
		assert(player.body_skin.get_parent() == player.torso and player.body_armor.get_parent() == player.torso)
		var hull := player.body_skin.mesh.get_aabb()
		widths.append(hull.size.x)
		assert(hull.size.x < 0.58 and hull.size.y > 0.47 and hull.end.z < 0.17)
		var surfaces := player.body_skin.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = surfaces[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = surfaces[Mesh.ARRAY_NORMAL]
		var raw_ix: Variant = surfaces[Mesh.ARRAY_INDEX]
		var ix: PackedInt32Array = raw_ix if raw_ix is PackedInt32Array else PackedInt32Array()
		assert(v.size() >= 200 and v.size() == n.size())
		var faces := ix.size() if not ix.is_empty() else v.size()
		for j in range(0,faces,3):
			var a := ix[j] if not ix.is_empty() else j
			var b := ix[j+1] if not ix.is_empty() else j+1
			var c := ix[j+2] if not ix.is_empty() else j+2
			assert((v[b]-v[a]).cross(v[c]-v[a]).dot(n[a]) < -0.000001)
		for stride in range(17):
			player.pose_orbit_stride(float(stride)*0.087,1.0,1.0)
			for leg in player.legs.values():
				var boot: MeshInstance3D = leg["foot"]
				var clearance := boot.position.y + boot.mesh.get_aabb().position.y
				assert(clearance > 0.001 and clearance < 0.18)
		player.reset_orbit_stride()
	assert(widths[0] > widths[1] and widths[3] > widths[2])
	print("ANDROID BODY SMOKE PASS: four fitted silhouettes, valid normals and grounded boot motion")

func _orbit_walk_smoke() -> void:
	var sample := _fixture()
	sample["stage"] = "Showdown"
	sample["next_to_act"] = null
	var atlas := cast_players[0]
	var chair := atlas.chair.global_transform
	for path: RefCounted in travel_paths:
		for step in range(201):
			var d: float = path.length*step/200.0
			var eye: Vector3 = path.camera_position(d)
			var target: Vector3 = path.point(d)
			for ray_step in range(21):
				var ray := eye.lerp(target,ray_step/20.0)
				var xz := Vector2(ray.x,ray.z)
				for wall: Rect2 in venue.walls:
					assert(not wall.grow(0.05).has_point(xz), "Walk camera crosses wall at %s" % xz)
				for solid: Rect2 in casino_floor.solids:
					assert(not solid.grow(0.05).has_point(xz), "Walk camera crosses furniture at %s" % xz)
	for i in range(1, orbit_walk.road.size()):
		for j in range(41):
			var p := orbit_walk.road[i-1].lerp(orbit_walk.road[i],float(j)/40.0)
			var footprint := Vector2(p.x,p.z)
			for wall: Rect2 in venue.walls:
				assert(not wall.grow(0.29).has_point(footprint))
			for solid: Rect2 in casino_floor.solids:
				assert(not solid.grow(0.29).has_point(footprint))
			if i > 1:
				assert(Vector2(p.x/2.92,p.z/1.82).length_squared() > 1.0)
	sample["side_table"] = {"hand":1,"game":"vote","target":"slots",
		"move":2,"stay":1,"abstain":1,"eligible":4,"passed":false}
	_apply(sample,1000)
	assert(shot_line.text.ends_with("STAY AT HOLD’EM") and not atlas.traveling)
	sample["side_table"]["passed"] = true
	assert(_public_vote(true).is_empty())
	sample["side_table"] = {"hand":1,"game":"slots","seat":0,"note":"walk_out",
		"orbit_travel":true,"walk_started_ms":1,"walk_ms":14000}
	_apply(sample,2000)
	assert(cameras["orbit_walk"].current and atlas.position.is_equal_approx(orbit_home.origin))
	_select(9500)
	assert(atlas.position.distance_to(orbit_home.origin)>5.0 and atlas.chair.global_transform.is_equal_approx(chair))
	assert(cameras["orbit_walk"].current and not pockets[0][0].visible and orbit_contact.visible)
	sample["side_table"].merge({"note":"activate","activate_started_ms":2,"activate_ms":2400},true)
	_apply(sample,16000)
	_select(17100)
	assert(cameras["orbit_control"].current and orbit_control_shot and not pockets[0][0].visible)
	assert(atlas.control_fingertip().distance_to(casino_floor.orbit_control_surface()) < 0.012)
	assert(is_equal_approx(casino_floor.orbit_control_button.position.y,CasinoFloor.ORBIT_CONTROL_LOCAL.y-CasinoFloor.ORBIT_CONTROL_TRAVEL))
	assert(atlas.chair.global_transform.is_equal_approx(chair))
	var arm: Dictionary = atlas.arms[1]
	var upper: MeshInstance3D = arm["upper"]
	var lower: MeshInstance3D = arm["lower"]
	assert(absf(upper.scale.y-1.0) < 0.01 and absf(lower.scale.y-1.0) < 0.01)
	_select(18300)
	assert(is_equal_approx(casino_floor.orbit_control_button.position.y,CasinoFloor.ORBIT_CONTROL_LOCAL.y))
	sample["side_table"].merge({"note":"spin","reels":[]},true)
	_apply(sample,18500)
	assert(atlas.position.is_equal_approx(OrbitWalk.PARK) and cameras["side_slots"].current)
	sample["side_table"].merge({"note":"walk_back","walk_started_ms":2},true)
	_apply(sample,20000)
	_select(34000)
	assert(atlas.position.is_equal_approx(orbit_home.origin) and atlas.traveling)
	live = true
	_select(35000)
	assert(not atlas.traveling and not orbit_contact.visible and atlas.transform.is_equal_approx(orbit_home) and cameras["wide"].current)
	live = false
	state = {}
	deal = DealTimeline.new()
	director = Director.new()
	print("ORBIT WALK SMOKE PASS: strict vote, clear route, fixed chair, no pocket exposure, stable return and outage recovery")

func _vega_walk_smoke() -> void:
	var sample := _fixture()
	sample["stage"] = "Showdown"
	sample["next_to_act"] = null
	var vega := cast_players[1]
	var chair := vega.chair.global_transform
	assert(vega_walk.length > 10.0 and vega_walk.length < 20.0)
	for i in range(1,vega_walk.road.size()):
		for j in range(81):
			var p := vega_walk.road[i-1].lerp(vega_walk.road[i],float(j)/80.0)
			var footprint := Vector2(p.x,p.z)
			for wall: Rect2 in venue.walls:
				assert(not wall.grow(0.29).has_point(footprint))
			for solid: Rect2 in casino_floor.solids:
				assert(not solid.grow(0.29).has_point(footprint))
			if i > 1:
				assert(Vector2(p.x/2.92,p.z/1.82).length_squared() > 1.0)
	sample["side_table"] = {"hand":1,"game":"blackjack","seat":1,"note":"walk_out",
		"blackjack_travel":true,"walk_started_ms":1,"walk_ms":14000}
	_apply(sample,2000)
	assert(cameras["orbit_walk"].current and vega.position.is_equal_approx(vega_home.origin))
	_select(9500)
	assert(vega.position.distance_to(vega_home.origin)>5.0 and vega.chair.global_transform.is_equal_approx(chair))
	assert(not cast_players[0].traveling and not pockets[1][0].visible and orbit_contact.visible)
	sample["side_table"].merge({"note":"left_card","left":[],"right":[]},true)
	_apply(sample,16000)
	assert(vega.position.is_equal_approx(venue.GAME_APPROACHES["blackjack"]) and cameras["side_blackjack"].current)
	sample["side_table"].merge({"note":"walk_back","walk_started_ms":2},true)
	_apply(sample,20000)
	_select(34000)
	assert(vega.position.is_equal_approx(vega_home.origin) and vega.traveling)
	live = true
	_select(35000)
	assert(not vega.traveling and not orbit_contact.visible and vega.transform.is_equal_approx(vega_home) and cameras["wide"].current)
	live = false
	state = {}
	deal = DealTimeline.new()
	director = Director.new()
	print("VEGA WALK SMOKE PASS: measured route, fixed chair, isolated actor and stale recovery")

func _rear_walk_smoke() -> void:
	# Rear-seat departure passes the club furniture rather than traversing
	# the table. Sample the modelled table, other chairs and bar footprint.
	var bar := Rect2(-5.02,-2.68,2.40,0.70)
	for seat in [2,3]:
		var road: RefCounted = travel_paths[seat]
		var home: Transform3D = travel_homes[seat]
		var duration: int = TRAVEL_MS[seat]
		var actor := cast_players[seat]
		var chair := actor.chair.global_transform
		assert(road.length > 15.0 and road.length < 32.0)
		for i in range(1,road.road.size()):
			for j in range(81):
				var p: Vector3 = road.road[i-1].lerp(road.road[i],float(j)/80.0)
				var spot := Vector2(p.x,p.z)
				assert(not bar.grow(0.29).has_point(spot))
				for wall: Rect2 in venue.walls:
					assert(not wall.grow(0.29).has_point(spot))
				for solid: Rect2 in casino_floor.solids:
					assert(not solid.grow(0.29).has_point(spot))
				for other in range(4):
					if other != seat:
						var center: Vector3 = travel_homes[other].origin
						assert(spot.distance_to(Vector2(center.x,center.z)) > 0.75)
				if i > 1:
					assert(Vector2(p.x/2.92,p.z/1.82).length_squared() > 1.0)
		var sample := _fixture()
		sample["stage"] = "Showdown"
		sample["next_to_act"] = null
		var game: String = TRAVEL_GAMES[seat]
		sample["side_table"] = {"hand":1,"game":game,"seat":seat,"note":"walk_out",
			TRAVEL_FLAGS[seat]:true,"walk_started_ms":1,"walk_ms":duration}
		_apply(sample,2000)
		assert(cameras["orbit_walk"].current and actor.position.is_equal_approx(home.origin))
		_select(2000+duration/2)
		assert(actor.position.distance_to(home.origin)>5.0 and actor.chair.global_transform.is_equal_approx(chair))
		assert(not pockets[seat][0].visible and orbit_contact.visible)
		sample["side_table"].merge({"note":"spin" if seat == 3 else "player","pick":"red" if seat == 3 else "player","left":[],"right":[]},true)
		_apply(sample,3000+duration)
		assert(actor.position.is_equal_approx(venue.GAME_APPROACHES[game]) and cameras["side_"+game].current)
		sample["side_table"].merge({"note":"walk_back","walk_started_ms":2},true)
		_apply(sample,5000+duration)
		_select(5000+duration*2)
		assert(actor.position.is_equal_approx(home.origin) and actor.traveling)
		live = true
		_select(8500+duration*2)
		assert(not actor.traveling and not orbit_contact.visible and actor.transform.is_equal_approx(home))
		live = false
		state = {}
		deal = DealTimeline.new()
		director = Director.new()
	print("REAR WALK SMOKE PASS: Nova and Echo, clear sampled paths, fixed chairs and stale recovery")

func _lounge_smoke() -> void:
	for seat in range(4):
		for sample in range(41):
			var spot := rail_service.route(float(sample)/40.0, seat)
			assert(Vector2(spot.x/2.8, spot.z/1.52).length() > 1.04)
		assert(rail_service.route(1.0, seat).distance_to(rail_service.serving_point(seat)) < 0.0003)
	var game := _fixture()
	for i in range(4):
		game["players"][i]["id"] = "safe-%d" % i
	game["spectator_session"] = "lounge-smoke"
	game["lounge"] = {"enabled":true,"schema_version":1,"hand":1,"service_round":1,"players":{
		"safe-0":{"enabled":true,"family":"focus","charge":20,"risk_delta":2,"bluff_delta":1,"focus_delta":4},
		"safe-1":{"enabled":true,"family":"pressure","charge":64,"risk_delta":12,"bluff_delta":7,"focus_delta":-4},
		"safe-2":{"enabled":true,"family":"balance","charge":80,"risk_delta":3,"bluff_delta":2,"focus_delta":1},
	}}
	game["players"][2]["eliminated"] = true
	_apply(game, 25)
	assert(not lounge_panel.visible and lounge.service == 1)
	game["lounge"]["service_round"] = 2
	game["lounge"]["hand"] = 2
	game["hand_number"] = 2
	_apply(game, 3300)
	assert(lounge.pending and not lounge_panel.visible)
	game["stage"] = "Showdown"
	_apply(game, 3400)
	assert(not lounge_panel.visible)
	game["next_to_act"] = null
	_apply(game, 3450)
	assert(lounge_panel.visible and lounge.seat == 1 and lounge_stats.text.ends_with("FOCUS -4"))
	assert(lounge_drink.text == "VEGA  /  Redline Highball")
	_apply(game, 4450)
	assert(lounge.served_at == 3450 and mira.arm.rotation.x > 0.2)
	assert(rail_service.tray.visible and not rail_service.seat_cups[1].visible)
	_apply(game, 5500)
	assert(rail_service.last_served == 1 and rail_service.seat_cups[1].visible)
	assert(not rail_service.cup_token.visible)
	live = true
	_select(8100)
	assert(not lounge_panel.visible and mira.arm.rotation == Vector3.ZERO and not rail_service.seat_cups[1].visible)
	_apply(game, 8150)
	assert(not lounge_panel.visible and not lounge.pending)
	game["lounge"]["model_orders"] = true
	_apply(game, 8200)
	assert(not lounge_panel.visible)
	game["lounge"]["rail_choice"] = {"hand": 2, "seat": "safe-0", "action": "order_drink", "source": "model"}
	_apply(game, 8300)
	assert(lounge_panel.visible and lounge.seat == 0 and lounge_stats.text == "ORDERED BY LOCAL AI")
	_apply(game, 8400)
	assert(lounge.served_at == 8300)
	_select(12800)
	_apply(game, 12900)
	assert(not lounge_panel.visible)
	game["lounge"]["rail_choice"] = {"hand": 3, "seat": "safe-0", "action": "pass", "source": "offline_fallback"}
	game["hand_number"] = 3
	game["lounge"]["hand"] = 3
	_apply(game, 13000)
	assert(not lounge_panel.visible)
	live = false
	state = {}
	lounge.reset()
	deal = DealTimeline.new()
	director = Director.new()
	print("LOUNGE SMOKE PASS: real fields, once per service, showdown only, stale reset")

func _capture(spec: String) -> void:
	capturing = true
	deals_enabled = false
	var split := spec.split(":", true, 1)
	if split.size() != 2 or split[1].is_empty():
		push_error("Use --capture=wide:/absolute/file.png")
		get_tree().quit(2)
		return
	var target := split[0]
	var portrait := -1
	if target == "casino":
		_cam(target, Vector3(-0.27,4.64,7.6), Vector3(0.24,0.65,0.1), 57)
	elif target == "east":
		_cam(target, Vector3(2.30,3.10,16.9), Vector3(5.4,0.85,12.2), 64)
	elif target == "venue_concourse":
		_cam(target, Vector3(0,2.15,8.0), Vector3(0,1.25,20.0), 66)
	elif target == "venue_pit":
		_cam(target, Vector3(2.40,3.10,22.2), Vector3(5.8,0.8,12.0), 63)
	elif target == "venue_arcade":
		_cam(target, Vector3(-2.35,2.85,14.8), Vector3(-5.7,1.2,10.4), 63)
	elif target == "venue_ghost":
		_cam(target, Vector3(-2.30,2.70,22.2), Vector3(-5.3,0.75,19.2), 59)
	elif Curator.SHOTS.has(target):
		var take: Array = Curator.SHOTS[target]
		_cam(target,take[0],take[1],take[2])
	elif target.begins_with("plan_"):
		var key := target.trim_prefix("plan_")
		var views := {
			"spine":[Vector3(0,2.57,22.70),Vector3(0,1.43,40.95),63],
			"salon":[Vector3(2.48,2.75,24.48),Vector3(7.45,1.14,29.0),60],
			"switchyard":[Vector3(-2.52,2.80,29.86),Vector3(-7.17,1.18,25.58),59],
			"vault":[Vector3(2.55,2.75,38.81),Vector3(7.19,1.23,34.19),59],
			"house":[Vector3(-2.48,2.85,33.91),Vector3(-7.21,1.14,38.55),59],
			"court":[Vector3(0,2.61,41.10),Vector3(0,1.63,44.83),74],
		}
		if not views.has(key):
			push_error("Unknown masterplan capture: " + target)
			get_tree().quit(2)
			return
		var take: Array = views[key]
		_cam(target,take[0],take[1],take[2])
	elif target in ["gallery_pit","gallery_arcade","gallery_ghost"]:
		var take: Array = {
			"gallery_pit":[Vector3(5.6,2.10,18.02),Vector3(8.94,1.93,17.02)],
			"gallery_arcade":[Vector3(-5.03,1.89,12.59),Vector3(-8.95,1.62,11.93)],
			"gallery_ghost":[Vector3(-5.56,1.83,18.67),Vector3(-7.10,1.49,15.67)]
		}[target]
		_cam(target,take[0],take[1],44)
	elif target == "lounge":
		_cam(target,Vector3(-3.60,2.30,2.12),Vector3(-5.82,0.68,-0.62),53)
	elif target in ["felt_blackjack", "felt_baccarat"]:
		var baccarat := target == "felt_baccarat"
		var spot := CasinoFloor.BACCARAT if baccarat else CasinoFloor.BLACKJACK
		_cam(target, spot + Vector3(-0.19,2.23 if baccarat else 2.15,1.74),
			spot + Vector3(0,0.82,0), 43)
	elif target in ["cast0", "cast1", "cast2", "cast3"]:
		portrait = int(target.trim_prefix("cast"))
		var player: TablePlayer = cast_players[portrait]
		var location := player.position - player.basis.z * 1.73 + player.basis.x * 0.63
		_cam(target,location+Vector3(0,1.47,0),player.position+Vector3(0,1.10,0),43)
	elif target in ["grip0", "grip1", "grip2", "grip3"]:
		var glove := int(target.trim_prefix("grip"))
		var token: Vector3 = chip_positions[glove]
		var player: TablePlayer = cast_players[glove]
		var side := signf(player.to_local(token).x)
		var view := token - player.basis.z * 0.36 + player.basis.x * (-0.39*side)
		_cam(target,view+Vector3(0,0.37,0),token+Vector3(0,0.02,0),37)
	elif target in ["service0", "service1", "service2", "service3"]:
		var delivery_seat := int(target.right(1))
		var serving_point := rail_service.serving_point(delivery_seat)
		var side := serving_point.normalized()
		side.y = 0.0
		_cam(target, serving_point + side * 2.45 + Vector3(0,0.70,0), serving_point - side * 0.65 - Vector3(0,0.35,0), 57)
	elif (not cameras.has(target) and target != "servicewide") or target == "wager":
		push_error("Unknown capture angle: " + target)
		get_tree().quit(2)
		return
	var game := _fixture()
	if target == "orbit_control":
		game["stage"] = "Showdown"
		game["next_to_act"] = null
		game["side_table"] = {"hand":1,"game":"slots","seat":0,"note":"activate",
			"orbit_travel":true,"activate_started_ms":1,"activate_ms":2400}
	elif target == "orbit_walk":
		game["stage"] = "Showdown"
		game["next_to_act"] = null
		if "--nova-walk" in OS.get_cmdline_user_args():
			game["side_table"] = {"hand":1,"game":"baccarat","seat":2,"note":"walk_out",
				"baccarat_travel":true,"walk_started_ms":1,"walk_ms":21000}
		elif "--echo-walk" in OS.get_cmdline_user_args():
			game["side_table"] = {"hand":1,"game":"roulette","seat":3,"note":"walk_out",
				"roulette_travel":true,"walk_started_ms":1,"walk_ms":24000}
		elif "--vega-walk" in OS.get_cmdline_user_args():
			game["side_table"] = {"hand":1, "game":"blackjack", "seat":1, "note":"walk_out",
				"blackjack_travel":true, "walk_started_ms":1, "walk_ms":14000}
		else:
			game["side_table"] = {"hand":1, "game":"slots", "seat":0, "note":"walk_out",
				"orbit_travel":true, "walk_started_ms":1, "walk_ms":14000}
	elif target == "showdown" or target == "board":
		game["community_cards"] = [{"rank":3,"suit":"clubs"},{"rank":13,"suit":"hearts"},{"rank":7,"suit":"diamonds"}]
		if target == "showdown":
			game["community_cards"].append_array([{"rank":9,"suit":"hearts"},{"rank":2,"suit":"clubs"}])
			game["presentation"] = {"recap":{"visible":true,"winners":[{"id":"fixture-1"}],"amount":450}}
		game["stage"] = "Showdown" if target == "showdown" else "Flop"
		game["pot"] = 0 if target == "showdown" else 450
		game["next_to_act"] = null
	elif target == "side_blackjack":
		game["stage"] = "Showdown"
		game["next_to_act"] = null
		game["side_table"] = {"hand":game["hand_number"],"seat":0,"game":"blackjack","note":"stand",
			"left":[{"rank":7,"suit":"hearts"},{"rank":11,"suit":"clubs"}],
			"right":[{"rank":10,"suit":"spades"}],"player_total":{"value":17,"soft":false},
			"dealer_hole_hidden":true,"dealer_up_total":{"value":10,"soft":false}}
		if "--blackjack-reveal" in OS.get_cmdline_user_args():
			game["side_table"].merge({"note":"right_card","dealer_hole_hidden":false,
				"dealer_total":{"value":17,"soft":false}}, true)
			game["side_table"]["right"].append({"rank":7,"suit":"clubs"})
	elif target == "side_baccarat":
		game["stage"] = "Showdown"
		game["next_to_act"] = null
		game["side_table"] = {"hand":game["hand_number"],"seat":0,"game":"baccarat",
			"note":"loss","pick":"banker","winning_side":"player","settled":true,"delta":-100,
			"left":[{"rank":2,"suit":"hearts"},{"rank":3,"suit":"clubs"},{"rank":2,"suit":"diamonds"}],
			"right":[{"rank":4,"suit":"spades"},{"rank":2,"suit":"clubs"}],
			"player_total":7,"banker_total":6}
		if "--baccarat-third" in OS.get_cmdline_user_args():
			game["side_table"].merge({"note":"left_card","settled":false}, true)
			game["side_table"].erase("winning_side")
			game["side_table"].erase("delta")
	elif target in ["side_craps", "side_sic_bo"]:
		game["stage"] = "Showdown"
		game["next_to_act"] = null
		var craps := target == "side_craps"
		game["side_table"] = {"hand":game["hand_number"],"seat":0,"game":"craps" if craps else "sic_bo",
			"note":"win","pick":"pass_line" if craps else "big","point":6 if craps else null,
			"dice":[3,3] if craps else [4,5,3],"total":6 if craps else 12,"delta":10,"settled":true}
		if "--dice-pit-roll" in OS.get_cmdline_user_args():
			game["side_table"].merge({"note":"roll","settled":false}, true)
			game["side_table"].erase("dice")
			game["side_table"].erase("total")
			game["side_table"].erase("delta")
			for option in OS.get_cmdline_user_args():
				if option.begins_with("--dice-motion-file="):
					var motion_path := option.trim_prefix("--dice-motion-file=")
					var motion: Variant = JSON.parse_string(FileAccess.get_file_as_string(motion_path))
					assert(motion is Dictionary and motion.has("frames") and motion.has("step_ms"),
						"Dice motion evidence missing or malformed")
					game["side_table"]["motion"] = motion
	elif target == "side_roulette":
		game["stage"] = "Showdown"
		game["next_to_act"] = null
		game["side_table"] = {"hand":game["hand_number"],"seat":0,"game":"roulette",
			"note":"win","pick":"red","number":32,"color":"red","delta":10,"settled":true}
		if "--roulette-spin" in OS.get_cmdline_user_args():
			game["side_table"] = {"hand":game["hand_number"],"seat":0,"game":"roulette",
				"note":"spin","pick":"red","settled":false}
	elif target == "side_liars_dice":
		game["stage"] = "Showdown"
		game["next_to_act"] = null
		game["side_table"] = {"hand":game["hand_number"], "seat":0, "opponent":1,
			"game":"liars_dice", "actor":1, "bid":[2,5], "note":"reveal",
			"settled":true, "found":2, "bidder":0, "winner":0, "rolls":[[1,5,2],[5,3,2]]}
		if "--dice-call" in OS.get_cmdline_user_args():
			game["side_table"].merge({"note":"called", "settled":false}, true)
			game["side_table"].erase("rolls")
	elif target == "side_slots":
		game["stage"] = "Showdown"
		game["next_to_act"] = null
		game["side_table"] = {"hand":game["hand_number"], "seat":0, "game":"slots",
			"note":"win", "settled":true, "reels":["star","star","star"], "delta":60}
		if "--orbit-spin" in OS.get_cmdline_user_args():
			game["side_table"].merge({"note":"spin","settled":false,"reels":[]}, true)
			game["side_table"].erase("delta")
		elif "--orbit-lock" in OS.get_cmdline_user_args():
			game["side_table"].merge({"note":"reel_stop","settled":false,"reels":["star","star"]}, true)
			game["side_table"].erase("delta")
	elif target.begins_with("pocket"):
		game["next_to_act"] = int(target.trim_prefix("pocket"))
	_apply(game, 0)
	if portrait >= 0 or target == "bar" or target.begins_with("service"):
		action_line.hide()
	if Curator.SHOTS.has(target):
		cameras[target].make_current()
		action_line.hide()
		var index := Curator.ROOMS.find(target.trim_prefix("art_"))
		score_line.text = Curator.ART[index][1].to_upper()
		shot_line.text = "CURATED COLLECTION   /   NATIVE PLACEMENT"
	elif target.begins_with("plan_"):
		cameras[target].make_current()
		action_line.hide()
		var key := target.trim_prefix("plan_")
		score_line.text = "GRAND CONCOURSE" if key == "spine" else venue.masterplan.LABELS[key]
		shot_line.text = "VENUE MASTERPLAN   /   RESERVED SPACE"
	elif target in ["gallery_pit","gallery_arcade","gallery_ghost"]:
		cameras[target].make_current()
		action_line.hide()
		score_line.text = "RAINLINE WALL GALLERY"
		shot_line.text = {"gallery_pit":"THE GILDED WHEEL", "gallery_arcade":"ORBIT AFTER DARK",
			"gallery_ghost":"GHOST FREQUENCY"}[target]
	elif target in ["casino", "east", "lounge", "felt_blackjack", "felt_baccarat", "venue_concourse", "venue_pit", "venue_arcade", "venue_ghost"]:
		cameras[target].make_current()
		action_line.hide()
		score_line.text = {"casino":"RAINLINE CASINO FLOOR", "east":"THE PIT / TABLE GAMES","venue_concourse":"RAINLINE CONCOURSE","venue_pit":"THE PIT / TABLE GAMES","venue_arcade":"ORBIT ARCADE","venue_ghost":"GHOST LOUNGE", "lounge":"RAINLINE LOUNGE", "felt_blackjack":"BLACKJACK FELT", "felt_baccarat":"BACCARAT FELT"}[target]
		shot_line.text = "SCENE PREVIEW   /   NO LIVE PLAY"
	elif target == "bar" or target.begins_with("service"):
		cameras["wide" if target == "servicewide" else target].make_current()
		lounge.seat = int(target.right(1)) if target in ["service0","service1","service2","service3"] else 1
		lounge.drink = ["Chrome Old Fashioned", "Redline Highball", "Blue Shift Spritz", "Violet Smoke Martini"][lounge.seat]
		lounge.stats = "LOAD 64%    RISK +12    BLUFF +7    FOCUS -4"
		lounge.tint = Color("#ff4f87")
		lounge.served_at = 0
		var service_frame := 1750 if "--service-in-flight" in OS.get_cmdline_user_args() else 2700
		_update_lounge_panel(service_frame if target.begins_with("service") else 1050, true)
		score_line.text = "BETWEEN HANDS"
		shot_line.text = "RAIL SERVICE   /   FIXTURE" if target.begins_with("service") else "SYNTH BAR   /   FIXTURE"
	elif portrait >= 0:
		cameras[target].make_current()
		score_line.text = NAMES[portrait]
		shot_line.text = "PLAYER %02d   /   %s" % [portrait+1, TableTalk.ROLES[portrait]]
		_present_caption(portrait, TableTalk.LINES[portrait][0])
	elif target.begins_with("grip"):
		var glove := int(target.trim_prefix("grip"))
		cameras[target].make_current()
		score_line.text = NAMES[glove] + "   /   CHIP TRANSFER"
		shot_line.text = "HAND DETAIL   /   FIXTURE"
		_start_chip_move(glove)
		cast_players[glove].transfer = 0.7
	elif target == "orbit_control":
		_select(1100)
	elif target == "orbit_walk":
		var duration: int = int(game["side_table"]["walk_ms"])
		var entry := "--orbit-walk-entry" in OS.get_cmdline_user_args()
		_select(roundi(float(duration)*(0.67 if entry else 0.46)))
	elif target == "side_slots":
		_select(360)
	elif target in ["side_craps","side_sic_bo"] and game["side_table"].has("motion"):
		_select(225)
		assert(dice_pit.dice[0].visible and shot_line.text.begins_with("PHYSICAL DICE IN MOTION"))
	elif target != "wide":
		_select(2500)
	assert(cameras["wide" if target == "servicewide" else target].current)
	for i in range(cast_players.size()):
		cast_players[i].pose_amount = 1.0 if i == (portrait if portrait >= 0 else table_actor) else 0.0
		if not cast_players[i].traveling:
			cast_players[i].apply_pose(0.0)
	for _frame in range(3):
		await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	var status := frame.save_png(split[1])
	print("CAPTURE ", target, " ", frame.get_width(), "x", frame.get_height(), " error=", status)
	get_tree().quit(0 if status == OK else 1)

func _deal_smoke() -> void:
	var game := _fixture()
	game["spectator_session"] = "test-1"
	_apply(game, 0)
	assert(cameras["wide"].current)
	assert(pockets[0][0].get_parent().visible and not pockets[0][0].visible)
	assert(not pockets[1][0].get_parent().visible)
	assert(pockets[0][0].get_parent().position == DEAL_ORIGIN)
	_apply(game, 150)
	assert(deal.pocket_at == 0)
	assert(pockets[0][0].get_parent().position.y > 0.95)
	assert(dealer_arm.rotation.x > 0.0)
	_select(950)
	for i in range(4):
		for rank in pockets[i]:
			var card: MeshInstance3D = rank.get_parent()
			assert(card.position == card.get_meta("landing") and card.visible and not rank.visible)
	game["stage"] = "Flop"
	game["community_cards"] = [{"rank":3,"suit":"clubs"},{"rank":13,"suit":"hearts"},{"rank":7,"suit":"diamonds"}]
	_apply(game, 1000)
	_select(1119)
	assert(board[0].get_parent().visible and not board[0].visible and not board[1].get_parent().visible)
	_apply(game, 1220)
	assert(deal.board_at == 1000 and not board[2].get_parent().visible)
	_select(1750)
	assert(board[0].visible and board[1].visible and board[2].visible)
	game["stage"] = "Turn"
	game["community_cards"].append({"rank":9,"suit":"hearts"})
	_apply(game, 2000)
	assert(board[0].visible and not board[3].visible and deal.board_at == 2000)
	game["stage"] = "River"
	game["community_cards"].append({"rank":2,"suit":"clubs"})
	_apply(game, 2800)
	assert(board[3].visible and not board[4].visible and deal.board_at == 2800)
	game["stage"] = "Showdown"
	_apply(game, 2850)
	assert(board[4].visible and not deal.board_active(2850))
	live = true
	_select(5400)
	assert(not board[4].get_parent().visible and not pockets[0][0].get_parent().visible)
	assert(dealer_arm.rotation == Vector3.ZERO)
	game = _fixture()
	_apply(game, 5500)
	assert(deal.pocket_at == -1 and pockets[0][0].get_parent().visible)
	game["hand_number"] = 2
	game["next_to_act"] = null
	var later_cards: Array = game["players"][3]["hole_cards"]
	game["players"][3]["hole_cards"] = []
	_apply(game, 5900)
	assert(not pockets[0][0].get_parent().visible and deal.pocket_at == -1)
	game["players"][3]["hole_cards"] = later_cards
	_apply(game, 6000)
	assert(deal.pocket_at == 6000 and not board[0].get_parent().visible)
	game["spectator_session"] = "test-2"
	game["stage"] = "River"
	game["community_cards"] = [{"rank":3,"suit":"clubs"},{"rank":13,"suit":"hearts"},{"rank":7,"suit":"diamonds"},{"rank":9,"suit":"hearts"},{"rank":2,"suit":"clubs"}]
	_apply(game, 6100)
	assert(deal.pocket_at == -1 and deal.board_at == -1 and board[4].visible)
	live = false
	state = {}
	deal.clear()
	director = Director.new()
	print("DEAL SMOKE PASS: ordered, landed, concealed, reconnected")

func _deal_demo() -> void:
	captions_enabled = false
	# Local fixture only, mirroring the real polling rhythm and street changes.
	var demo := _fixture()
	demo["next_to_act"] = null
	var cards := [{"rank":3,"suit":"clubs"},{"rank":13,"suit":"hearts"},{"rank":7,"suit":"diamonds"},{"rank":9,"suit":"hearts"},{"rank":2,"suit":"clubs"}]
	await get_tree().create_timer(1.0).timeout
	_apply(demo, Time.get_ticks_msec())
	await get_tree().create_timer(2.7).timeout
	for street in ["Flop", "Turn", "River", "Showdown"]:
		var n := 3 if street == "Flop" else (4 if street == "Turn" else 5)
		demo["stage"] = street
		demo["community_cards"] = cards.slice(0,n)
		_apply(demo, Time.get_ticks_msec())
		await get_tree().create_timer(2.7).timeout

func _action_smoke() -> void:
	var game := _fixture()
	game.merge({"spectator_session":"action-test","event_sequence":10,"action_history":[]})
	_apply(game, 0)
	_select(950)
	assert(action_line.text == "ATLAS ON TURN")
	var history: Array = game["action_history"]
	history.append({"seat":0,"action":"check","amount":0})
	game["event_sequence"] += 1
	_apply(game, 1210)
	assert(action_line.text == "ATLAS CHECKS" and cast_players[0].reaction == "check")
	cast_players[0].update_pose(true, 0.0, 0.4)
	assert(cast_players[0].helmet.rotation.x < -0.40)
	_apply(game, 1450)
	assert(action_at == 1210 and cast_players[0].reaction_age > 0.0)
	_select(3250)
	assert(action_line.text == "ATLAS CHECKS")
	history.append({"seat":1,"action":"fold","amount":0})
	game["event_sequence"] += 1
	game["next_to_act"] = 1
	game["players"][1]["folded"] = true
	_apply(game, 3400)
	assert(action_line.text == "VEGA FOLDS" and cast_players[1].reaction == "fold")
	assert(not pockets[1][0].get_parent().visible)
	live = true
	_select(6000)
	assert(not action_line.visible and cast_players[1].reaction.is_empty())
	game["spectator_session"] = "replacement"
	_apply(game, 6100)
	assert(action_copy.is_empty() and cast_players[1].reaction.is_empty())
	live = false
	state = {}
	chip_cues.reset()
	deal.clear()
	director = Director.new()
	print("ACTION SMOKE PASS: executed cues, deduplication, stale clearing")
