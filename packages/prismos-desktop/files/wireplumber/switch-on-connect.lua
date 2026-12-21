-- Prism OS: sound moves to a USB or Bluetooth speaker or headset the first
-- time it connects, as on Windows. Without this WirePlumber keeps the output
-- picked last while it is still there, so a new Bluetooth speaker stayed
-- silent until it was chosen by hand.
--
-- Only the first time: a device the PC has had before keeps out of the way,
-- and the output picked in Settings or the sound flyout stays the default
-- (#355). Switching on every connect took sound away from it whenever a USB
-- headset, microphone or dock came back: unplugged and plugged in, woken
-- from sleep, or made again by a change of its profile. When the device
-- that comes back is the one picked last, WirePlumber moves sound back to
-- it itself.
--
-- This replaces PipeWire's module-switch-on-connect, which could not tell a
-- device connecting from one found while the session starts: a USB speaker
-- always plugged in took over at every sign-in from the output picked in
-- Settings (#155). Devices that appear in the first moments after
-- WirePlumber starts are being found, not connected, and only count as had.
--
-- Only USB and Bluetooth outputs count: never the PC's own sound card,
-- anything over HDMI or DisplayPort, or a virtual output such as Mono audio.

log = Log.open_topic ("s-default-nodes")

-- How long after WirePlumber starts a device is still being found. USB
-- sound cards present at sign-in show up within a couple of seconds.
local settle_msec = 20000
local settled = false
Core.timeout_add (settle_msec, function ()
  settled = true
  return false
end)

-- Every USB and Bluetooth sound device this PC has had, by device name.
local known_state = State ("prismos-known-outputs")
local known = known_state:load ()

local function counts (name)
  if not name then
    return false
  end
  local lower = string.lower (name)
  if lower:find ("hdmi", 1, true) or lower:find ("displayport", 1, true) then
    return false
  end
  return lower:find ("^bluez_output%.") ~= nil or lower:find ("^alsa_output%.usb%-") ~= nil
end

local function device_name (event, node)
  local id = node.properties ["device.id"]
  if id then
    local om = event:get_source ():call ("get-object-manager", "device")
    local device = om:lookup { Constraint { "bound-id", "=", id, type = "gobject" } }
    if device and device.properties ["device.name"] then
      return device.properties ["device.name"]
    end
  end
  return node.properties ["node.name"]
end

-- Devices used before this list existed: WirePlumber keeps the outputs of
-- every device it has played through in default-routes, keyed by the
-- device's name and a colon.
local function had_before (name)
  local routes = State ("default-routes"):load ()
  local prefix = name .. ":"
  for key in pairs (routes) do
    if key:sub (1, #prefix) == prefix then
      return true
    end
  end
  return false
end

SimpleEventHook {
  name = "prismos/switch-on-connect",
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "node-added" },
      Constraint { "media.class", "=", "Audio/Sink", type = "pw-global" },
    },
  },
  execute = function (event)
    local node = event:get_subject ()
    local name = node.properties ["node.name"]
    if not counts (name) then
      return
    end
    local device = device_name (event, node)
    if known [device] then
      return
    end
    local first = settled and not had_before (device)
    known [device] = "1"
    known_state:save_after_timeout (known)
    if not first then
      return
    end
    local om = event:get_source ():call ("get-object-manager", "metadata")
    local metadata = om:lookup { Constraint { "metadata.name", "=", "default" } }
    if not metadata then
      return
    end
    log:info (node, "Prism OS: " .. name .. " connected for the first time, sound moves to it")
    metadata:set (0, "default.configured.audio.sink", "Spa:String:JSON",
                  Json.Object { ["name"] = name }:to_string ())
  end
}:register ()
