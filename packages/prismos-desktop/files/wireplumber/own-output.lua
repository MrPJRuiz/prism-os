-- Prism OS: a laptop's own speakers or headphones stay the default when a
-- monitor with sound over HDMI or DisplayPort is plugged in, as on Windows.
--
-- WirePlumber makes the output with the highest priority the default, and
-- the sound chips in most laptops (Intel SOF and other HDA cards set up by
-- UCM) rank every HDMI and DisplayPort output far above the speakers: 1100
-- and up against 100. So with a monitor plugged in, sound went to the
-- monitor, which often has no speakers of its own, and nothing came out
-- anywhere. The start-up sound still played, as it comes in the moment
-- after signing in before the monitor tells the sound card it is there
-- again (#401).
--
-- Only a PC with speakers built in does this: a laptop, or an all in one.
-- On a desktop without them a monitor's speakers are often the only sound
-- there is, and an analog socket that cannot tell whether anything is in it
-- must not take over from them (#372).
--
-- This only changes the default WirePlumber picks by itself. An output
-- picked in Settings or the sound flyout, a monitor's HDMI included, still
-- wins: WirePlumber ranks picked outputs (find-selected-default-node and
-- find-stored-default-node) above anything chosen here.

log = Log.open_topic ("s-default-nodes")
nutils = require ("node-utils")
cutils = require ("common-utils")

local function external (props)
  local text = string.lower ((props ["node.name"] or "") .. " " .. (props ["node.description"] or ""))
  return text:find ("hdmi", 1, true) ~= nil or text:find ("displayport", 1, true) ~= nil
end

-- A real output: the PC's sound card, a USB one or Bluetooth. Not a
-- virtual output such as Mono audio or one an app made.
local function hardware (props)
  local api = props ["device.api"]
  return api == "alsa" or api == "bluez5"
end

local function says_speaker (text)
  return string.lower (text or ""):find ("speaker", 1, true) ~= nil
end

-- Built into the PC: on its own board, never USB or Bluetooth.
local function built_in (device)
  local props = device.properties
  local bus = props ["device.bus"]
  return props ["device.api"] == "alsa" and bus ~= "usb" and bus ~= "bluetooth"
      and (props ["device.form-factor"] == nil or props ["device.form-factor"] == "internal")
end

-- Whether the PC has speakers of its own, in any of its sound card's
-- profiles. A laptop's headphones profile leaves the speakers out, and
-- headphones plugged in must still come before a monitor.
local function has_speakers (source, available)
  for _, props in ipairs (available) do
    if props ["device.api"] == "alsa" and not external (props)
        and says_speaker (props ["node.name"])
        and not (props ["node.name"] or ""):find ("^alsa_output%.usb%-") then
      return true
    end
  end
  local om = source:call ("get-object-manager", "device")
  for device in om:iterate { Constraint { "device.api", "=", "alsa" } } do
    if built_in (device) then
      for p in device:iterate_params ("EnumRoute") do
        local route = cutils.parseParam (p, "EnumRoute")
        if route and route.direction == "Output"
            and (says_speaker (route.name) or says_speaker (route.description)) then
          return true
        end
      end
    end
  end
  return false
end

SimpleEventHook {
  name = "prismos/prefer-own-output",
  after = "default-nodes/find-best-default-node",
  before = { "default-nodes/find-selected-default-node",
             "default-nodes/find-stored-default-node" },
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "select-default-node" },
      Constraint { "default-node.type", "=", "audio.sink" },
    },
  },
  execute = function (event)
    local available = event:get_data ("available-nodes")
    available = available and available:parse ()
    if not available then
      return
    end

    local selected = event:get_data ("selected-node")
    local chosen = nil
    for _, props in ipairs (available) do
      if props ["node.name"] == selected then
        chosen = props
      end
    end
    if not chosen or not external (chosen) then
      return
    end
    if not has_speakers (event:get_source (), available) then
      return
    end

    local best = nil
    local best_prio = 0
    for _, props in ipairs (available) do
      if hardware (props) and not external (props) then
        local prio = nutils.get_session_priority (props)
        if best == nil or prio > best_prio then
          best = props
          best_prio = prio
        end
      end
    end
    if not best then
      return
    end

    log:info (string.format ("Prism OS: %s rather than %s, as a screen only gets the sound when it is picked",
                             best ["node.name"], selected))
    event:set_data ("selected-node", best ["node.name"])
    event:set_data ("selected-node-priority", best_prio)
  end
}:register ()
