-- Run from the repository root with lua tests/rainline_obs_guard_test.lua.
local recording, streaming, tick, stop_rec, stop_live, scene, profile
local path = os.tmpname()
local sample = '{"type":"sample","elapsed_us":1000000,"frames":30,"stale_us":0,"event_sequence":1,"model_source":"ollama"}\n'
local stale = '{"type":"sample","elapsed_us":1000000,"frames":30,"stale_us":1000000,"event_sequence":1,"model_source":"ollama"}\n'
local function write(value, mode)
    local f = assert(io.open(path, mode or "ab"))
    f:write(value)
    f:close()
end
obslua = {
    obs_frontend_get_current_profile = function() return profile end,
    obs_frontend_get_current_scene_collection = function() return "AI Poker" end,
    obs_frontend_get_current_scene = function() return scene end,
    obs_source_get_name = function(source) return source end,
    obs_source_release = function() end,
    obs_frontend_recording_active = function() return recording end,
    obs_frontend_streaming_active = function() return streaming end,
    obs_frontend_recording_stop = function() stop_rec = stop_rec + 1; recording = false end,
    obs_frontend_streaming_stop = function() stop_live = stop_live + 1; streaming = false end,
    script_log = function() end,
    obs_data_get_string = function(s, k) return s[k] or "" end,
    obs_data_get_bool = function(s, k) return s[k] == true end,
    obs_data_get_int = function(s, k) return s[k] or 1 end,
    timer_add = function(callback) tick = callback end,
    timer_remove = function() end,
}
dofile("scripts/rainline_obs_guard.lua")
local function load_guard(record, minutes)
    recording, streaming, stop_rec, stop_live = false, false, 0, 0
    profile, scene = "Rainline test", "Gameplay"
    write(sample, "wb")
    script_load({path=path, profile=profile, collection="AI Poker", scene=scene,
                 armed=true, recording=record, minutes=minutes or 1})
    tick()
end
local function advance(value)
    if value then write(value) end
    script_tick(1)
    tick()
end
local function warm()
    advance(sample:gsub('"event_sequence":1', '"event_sequence":0'))
    for _ = 1, 2 do advance(sample) end
end
load_guard(true)
recording, streaming = true, true
advance()
assert(stop_rec == 1 and stop_live == 0)
load_guard(true)
warm()
recording = true
advance(sample)
assert(stop_rec == 0)
for _ = 1, 12 do advance(stale) end
assert(stop_rec == 1 and stop_live == 0)
load_guard(false)
warm()
streaming, recording = true, true
advance(sample)
for _ = 1, 60 do advance(sample) end
assert(stop_live == 1 and stop_rec == 0)
load_guard(false)
profile, streaming = "Unrelated", true
for _ = 1, 12 do advance() end
assert(stop_live == 0)
load_guard(false)
warm()
streaming = true
advance(sample)
scene = "Unintended"
advance(sample)
assert(stop_live == 1)
load_guard(true)
warm()
recording = true
advance(sample)
write('{"type":"sample"', "ab")
for _ = 1, 12 do advance() end
assert(stop_rec == 1)
load_guard(true, 10)
warm()
recording = true
advance(sample)
for _ = 1, 179 do advance(sample) end
assert(stop_rec == 1)
load_guard(true)
warm()
recording = true
advance(sample)
for _ = 1, 12 do advance(sample:gsub("ollama", "fallback")) end
assert(stop_rec == 1)
os.remove(path)
print("Rainline OBS guard checks passed")
