extends Node
## Private rehearsal only. Captions and the game clock never wait for speech.

const ENDPOINT := "http://127.0.0.1:8766/v1/rainline/line"
const DEADLINE_MS := 1700
var endpoint := ENDPOINT
var request := HTTPRequest.new()
var audio := AudioStreamPlayer.new()
var current := ""
var requested := ""
var expires_at := 0
var busy := false
var audit := false

func _ready() -> void:
	audit = "--audit-feed" in OS.get_cmdline_user_args()
	request.timeout = 2.5
	request.body_size_limit = 384128
	request.max_redirects = 0
	request.use_threads = true
	add_child(request)
	request.request_completed.connect(_finished)
	audio.volume_db = -7.0
	add_child(audio)

func observe(key: String, seat: int, line: String) -> void:
	if current == key:
		return
	current = key
	audio.stop()
	if busy or key == requested or key.is_empty() or seat < 0 or line.is_empty():
		return
	requested = key
	expires_at = Time.get_ticks_msec() + DEADLINE_MS
	busy = request.request(endpoint, ["Content-Type: application/json"], HTTPClient.METHOD_POST,
		JSON.stringify({"seat": seat, "line": line})) == OK

func _finished(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	busy = false
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or not eligible(Time.get_ticks_msec()):
		return
	var clip := AudioStreamWAV.load_from_buffer(body)
	if clip == null or clip.stereo or clip.format != AudioStreamWAV.FORMAT_16_BITS or clip.get_length() > 4.0:
		return
	audio.stream = clip
	audio.play()
	if audit:
		print("RAINLINE QWEN VOICE: cue started")

func eligible(now: int) -> bool:
	return not current.is_empty() and requested == current and now <= expires_at
