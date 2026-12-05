-- Install via OBS Tools > Scripts. Stops only an armed, dedicated output.
-- The guard never starts streaming and does not need an OBS WebSocket or key.
local obs = obslua
local period_ms = 1000
local max_silence_ns = 12 * 1000000000
local max_game_silence_ns = 180 * 1000000000
local min_fresh_samples = 3
local cfg = {}
local primed, seen, last_good, started, reason = 0, nil, nil, nil, nil
local last_sequence, last_progress
local time_ns = 0

function script_tick(seconds)
    time_ns = time_ns + seconds * 1000000000
end

local function sample(path)
    local file = io.open(path, "rb")
    if not file then return nil end
    local length = file:seek("end")
    if not length or length == 0 then file:close(); return nil end
    file:seek("set", math.max(0, length - 2048))
    local tail = file:read("*a")
    file:close()
    -- A partial write isn't a heartbeat. Check only the latest complete line.
    if not tail or not tail:match("\n$") then return nil end
    local line = tail:match("([^\n]+)\n$")
    if not line or not line:match('"type"%s*:%s*"sample"') then return nil end
    local elapsed = tonumber(line:match('"elapsed_us"%s*:%s*(%d+)'))
    local stale = tonumber(line:match('"stale_us"%s*:%s*(%d+)'))
    local frames = tonumber(line:match('"frames"%s*:%s*(%d+)'))
    if not elapsed or not stale or not frames then return nil end
    local sequence = tonumber(line:match('"event_sequence"%s*:%s*(%d+)'))
    local live_model = line:match('"model_source"%s*:%s*"ollama"') ~= nil
    return length, elapsed > 0 and stale == 0 and frames >= 10 and live_model, sequence
end

local function in_profile()
    return cfg.profile ~= "" and obs.obs_frontend_get_current_profile() == cfg.profile
end

local function in_scene()
    if cfg.scene == "" then return false end
    local source = obs.obs_frontend_get_current_scene()
    if not source then return false end
    local matches = obs.obs_source_get_name(source) == cfg.scene
    obs.obs_source_release(source)
    return matches
end

local function on_output()
    if cfg.recording then return obs.obs_frontend_recording_active() end
    return obs.obs_frontend_streaming_active()
end

local function stop_output(why)
    if not reason then
        reason = why
        obs.script_log(obs.LOG_WARNING, "Rainline guard stopping output: " .. why)
    end
    if cfg.recording then obs.obs_frontend_recording_stop()
    else obs.obs_frontend_streaming_stop() end
end

local function reset()
    primed, seen, last_good, started, reason = 0, nil, nil, nil, nil
    last_sequence, last_progress = nil, nil
end

local function tick()
    if not cfg.armed then return end
    if not in_profile() or obs.obs_frontend_get_current_scene_collection() ~= cfg.collection then
        if started and on_output() then stop_output("broadcast profile or scene collection changed")
        else reset() end
        return
    end
    if not in_scene() then
        if on_output() then stop_output("unexpected broadcast scene")
        else reset() end
        return
    end
    local current = time_ns
    local size, healthy, sequence = sample(cfg.path)
    if size and seen and size > seen and healthy and sequence then
        primed = primed + 1
        last_good = current
        if last_sequence and sequence > last_sequence then last_progress = current end
        if last_sequence and sequence < last_sequence then
            last_progress, primed = nil, 0
        end
        last_sequence = sequence
    elseif size ~= seen or not size then
        primed = 0
    end
    if not size or (seen and size < seen) then last_good, last_progress, last_sequence = nil, nil, nil end
    seen = size
    local ready = primed >= min_fresh_samples and last_good and current - last_good < max_silence_ns
        and last_progress and current - last_progress < max_game_silence_ns
    if not on_output() then started, reason = nil, nil; return end
    if not started then
        started = current
        if not ready then stop_output("feed not ready at output start"); return end
    end
    if reason then stop_output(reason)
    elseif not last_good or current - last_good >= max_silence_ns then stop_output("no fresh viewer samples")
    elseif not last_progress or current - last_progress >= max_game_silence_ns then stop_output("gameplay stopped progressing")
    elseif current - started >= cfg.limit_ns then stop_output("session time limit reached") end
end

function script_description()
    return "Stops an armed, dedicated Rainline output on stale viewer telemetry or at the session time limit. " ..
        "Enter the exact OBS profile, scene collection and scene. Use a new viewer telemetry file for each session. " ..
        "Test in recording mode first. This guard never starts output and does not verify Twitch delivery."
end

function script_defaults(settings)
    obs.obs_data_set_default_bool(settings, "recording", true)
    obs.obs_data_set_default_int(settings, "minutes", 30)
end

function script_properties()
    local p = obs.obs_properties_create()
    obs.obs_properties_add_text(p, "profile", "Exact OBS profile", obs.OBS_TEXT_DEFAULT)
    obs.obs_properties_add_text(p, "collection", "Exact OBS scene collection", obs.OBS_TEXT_DEFAULT)
    obs.obs_properties_add_text(p, "scene", "Exact capture scene", obs.OBS_TEXT_DEFAULT)
    obs.obs_properties_add_path(p, "path", "Viewer telemetry", obs.OBS_PATH_FILE, "JSONL (*.jsonl)", nil)
    obs.obs_properties_add_int(p, "minutes", "Maximum output minutes", 1, 240, 1)
    obs.obs_properties_add_bool(p, "recording", "Recording guard (uncheck for streaming)")
    obs.obs_properties_add_bool(p, "armed", "Arm guard")
    return p
end

function script_update(settings)
    -- Settings are fixed for an active guarded session.
    if started and on_output() then return end
    cfg = {
        profile = obs.obs_data_get_string(settings, "profile"),
        collection = obs.obs_data_get_string(settings, "collection"),
        scene = obs.obs_data_get_string(settings, "scene"),
        path = obs.obs_data_get_string(settings, "path"),
        limit_ns = math.max(1, math.min(240, obs.obs_data_get_int(settings, "minutes"))) * 60000000000,
        recording = obs.obs_data_get_bool(settings, "recording"),
        armed = obs.obs_data_get_bool(settings, "armed"),
    }
    reset()
end

function script_load(settings)
    script_update(settings)
    obs.timer_add(tick, period_ms)
end

function script_unload()
    if started and on_output() then stop_output("guard unloaded mid-session") end
    obs.timer_remove(tick)
end
