-- Prism OS: the speakers picked in Settings stay the default even when the
-- PC's sound card says nothing is plugged into their socket.
--
-- WirePlumber leaves an output out of the running for default while its
-- socket reports nothing plugged in. Many desktop boards say that about a
-- line out with speakers in it, because the socket's sensor isn't wired up
-- the way the driver expects. Then the speakers can't be the default at all:
-- picking them changes nothing, and sound goes to a monitor's HDMI whenever
-- the monitor is awake and nowhere while it sleeps (#372).
--
-- So the output picked last stays the default while its sound card still
-- has it, unless the card has another output of its own (not HDMI or
-- DisplayPort) that is plugged in. That keeps a laptop moving to its
-- speakers when headphones picked by hand are pulled out, on cards that
-- make the two separate outputs.

log = Log.open_topic ("s-default-nodes")
cutils = require ("common-utils")

local function external (text)
  local lower = string.lower (text or "")
  return lower:find ("hdmi", 1, true) or lower:find ("displayport", 1, true)
end

local function find_device (source, id)
  if not id then
    return nil
  end
  return source:call ("get-object-manager", "device"):lookup {
    Constraint { "bound-id", "=", id, type = "gobject" }
  }
end

local function active_profile (device)
  for p in device:iterate_params ("Profile") do
    local profile = cutils.parseParam (p, "Profile")
    if profile then
      return profile.index
    end
  end
  return nil
end

local function contains (list, value)
  for _, v in ipairs (list or {}) do
    if v == value then
      return true
    end
  end
  return false
end

-- Whether the node's only fault is a socket that says nothing is plugged
-- in, with no other socketed output on its card to go to instead.
local function only_unplugged (device, cpd)
  local unplugged = false
  for p in device:iterate_params ("Route") do
    local route = cutils.parseParam (p, "Route")
    if route and route.device == cpd then
      unplugged = route.available == "no"
    end
  end
  if not unplugged then
    return false
  end
  local profile = active_profile (device)
  for p in device:iterate_params ("EnumRoute") do
    local route = cutils.parseParam (p, "EnumRoute")
    if route and route.direction == "Output" and route.available ~= "no"
        and not external ((route.name or "") .. " " .. (route.description or ""))
        and (profile == nil or contains (route.profiles, profile)) then
      return false
    end
  end
  return true
end

SimpleEventHook {
  name = "prismos/keep-picked-output",
  after = { "default-nodes/find-best-default-node",
            "default-nodes/find-selected-default-node",
            "default-nodes/find-stored-default-node" },
  before = "default-nodes/apply-default-node",
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "select-default-node" },
      Constraint { "default-node.type", "=", "audio.sink" },
    },
  },
  execute = function (event)
    local source = event:get_source ()
    local metadata = source:call ("get-object-manager", "metadata"):lookup {
      Constraint { "metadata.name", "=", "default" }
    }
    local configured = metadata and metadata:find (0, "default.configured.audio.sink")
    configured = configured and Json.Raw (configured):parse ().name
    if not configured or configured == event:get_data ("selected-node") or external (configured) then
      return
    end

    local node = source:call ("get-object-manager", "node"):lookup {
      Constraint { "node.name", "=", configured },
      Constraint { "media.class", "=", "Audio/Sink" },
    }
    if not node then
      return
    end
    local props = node.properties
    local cpd = tonumber (props ["card.profile.device"])
    local device = find_device (source, props ["device.id"])
    if not cpd or not device or props ["device.api"] ~= "alsa" then
      return
    end
    if external (props ["node.description"]) or not only_unplugged (device, cpd) then
      return
    end

    log:info (node, "Prism OS: " .. configured .. " says nothing is plugged in, keeping it the default as it was picked")
    event:set_data ("selected-node", configured)
    event:set_data ("selected-node-priority", 30000 + (math.tointeger (props ["priority.session"]) or 0))
  end
}:register ()
