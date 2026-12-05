--[[ airplay_sync: automatic AirPlay latency compensation for VLC 3 on macOS.

A background Lua interface. Whenever a new file starts, and whenever the Mac's
audio output changes, it reads the latency CoreAudio reports for the default
output (through the `audiolatency` helper) and sets VLC's audio delay to the
opposite value. On an output with no significant latency it sets the delay
back to zero. A manual adjustment (J/K keys or Track Synchronization) is left
alone until the file or the output changes.
]]

local EXTRA_MS = 0        -- fine tuning in ms (negative = audio earlier)
local MIN_MS = 100        -- below this, no compensation
local POLL_S = 3

local HOME = os.getenv("HOME") or ""
local function find_helper()
  local candidates = {
    HOME .. "/Library/Application Support/org.videolan.vlc/lua/intf/audiolatency",
    "/opt/homebrew/bin/audiolatency",
    "/usr/local/bin/audiolatency",
  }
  local custom = os.getenv("AIRPLAY_SYNC_HELPER")
  if custom then table.insert(candidates, 1, custom) end
  for _, path in ipairs(candidates) do
    local f = io.open(path, "r")
    if f then f:close() return path end
  end
end
local HELPER = find_helper()
if HELPER then
  vlc.msg.info("[airplay_sync] started, helper: " .. HELPER)
else
  vlc.msg.err("[airplay_sync] audiolatency helper not found, see README")
end

local function output()
  if not HELPER then return nil end
  local p = io.popen('"' .. HELPER .. '" 2>/dev/null')
  if not p then return nil end
  local line = p:read("*l") or ""
  p:close()
  local kind, ms, name = line:match("^(%S+) (%-?%d+) (.*)$")
  if not kind then return nil end
  return kind, tonumber(ms), name
end

local last_input, last_dev = nil, nil

-- vlc.object.input() returns a new object on every call, so files are told
-- apart by their URI.
local function current_uri()
  local item = vlc.input.item()
  return item and item:uri() or nil
end

-- The global audio-desync setting makes the next files start already shifted,
-- without the second or two of lost audio a change during playback causes.
local function apply(input, kind, ms, name)
  local target = (ms >= MIN_MS) and -(ms + EXTRA_MS) or 0
  vlc.config.set("audio-desync", target)
  if input and vlc.var.get(input, "audio-delay") ~= target * 1000 then
    vlc.var.set(input, "audio-delay", target * 1000)   -- microseconds
    vlc.msg.info(string.format("[airplay_sync] %s (%s, %d ms) -> audio delay %d ms", name, kind, ms, target))
  end
end

-- VLC 3 has no vlc.misc.should_die(): loop until mwait fails on shutdown.
local tick = 0
while true do
  local input = vlc.object.input()
  local uri = input and current_uri() or nil
  local new_input = input and uri ~= last_input
  if new_input or tick % POLL_S == 0 then
    local kind, ms, name = output()
    if kind then
      local dev = kind .. ms .. name
      if new_input or dev ~= last_dev then apply(input, kind, ms, name) end
      last_dev = dev
    end
  end
  last_input = uri
  tick = tick + 1
  if not pcall(vlc.misc.mwait, vlc.misc.mdate() + 1000000) then break end
end
