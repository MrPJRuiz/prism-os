-- Prism OS: the sound setup a laptop uses, judged by what is plugged in.
--
-- Many laptop sound chips keep the speakers and the headphone socket in
-- separate profiles ("HiFi (HDMI1, HDMI2, HDMI3, Headphones, ...)" and
-- "HiFi (HDMI1, HDMI2, HDMI3, ..., Speaker)"), and the headphones one ranks
-- higher. With nothing in the socket that profile is marked unavailable and
-- the speakers one wins. But once a monitor is plugged in over HDMI, its
-- HDMI outputs make the headphones profile count as available too, so it
-- takes over and the laptop's speakers drop out of the sound list (#124).
--
-- On a card like that this picks the highest ranked profile whose own
-- outputs (anything but HDMI and DisplayPort) are actually there: the
-- speakers with the socket empty, the headphones once they are plugged in,
-- as Windows does.
--
-- WirePlumber only asks again when the card's profile list changes, and on
-- some cards (Intel SOF on a Galaxy Book3, #154) plugging in changes only
-- the outputs: the headphones profile counts as available either way,
-- because its microphones are always there. So a plug or unplug that
-- changes whether a socketed output is there asks again too.
--
-- It runs before WirePlumber's stored profile (device/find-stored-profile).
-- Once the speakers profile had been picked in the sound list, WirePlumber
-- kept going back to it, and plugging headphones in did nothing. So the
-- profile picked last only holds while it can play: one of its own outputs
-- is there and nothing plugged in is left out of it.
--
-- A profile with no outputs of its own (only HDMI or DisplayPort) is a
-- screen picked by hand, and it holds whatever is in the sockets. Without
-- that a desktop whose line out has a socket went back to it on every boot,
-- and the HDMI picked in the sound list was lost each time (#309). A
-- desktop counts as split too, as its line out and front headphone sockets
-- belong to only some of its profiles. The digital output (S/PDIF) is the
-- same: it has no socket that can tell, so it is only ever picked by hand,
-- and a headset in the front socket took sound off it (#355).
--
-- When every socket on the card says nothing is plugged in, the profile
-- picked last holds too. Some desktop boards say that about a line out with
-- speakers in it, and then the card went over to a monitor's HDMI each time
-- the monitor woke, taking the speakers out of the sound list (#372).

cutils = require ("common-utils")
log = Log.open_topic ("s-device")

local function external (route)
  local name = string.lower ((route.name or "") .. " " .. (route.description or ""))
  return name:find ("hdmi", 1, true) or name:find ("displayport", 1, true)
      or name:find ("iec958", 1, true) or name:find ("s/pdif", 1, true)
end

-- WirePlumber's own record of the profile picked last on each card
-- (device/state-profile.lua), read again each time as it saves it.
local state = State ("default-profile")

local function stored_profile (device, by_name, even_unplugged)
  if not Settings.get_boolean ("device.restore-profile") then
    return nil
  end
  local name = device.properties ["device.name"]
  local stored = name and state:load () [name]
  local profile = stored and by_name [stored]
  -- find-stored-profile passes over one that cannot play now, and so does
  -- this, so the best plugged-in one is picked instead.
  if profile == nil or (profile.available == "no" and not even_unplugged) then
    return nil
  end
  return profile
end

local function holds (profile, profiles, own, present, plugged)
  local index = profile.index
  -- Off, pro audio or a screen's sound: chosen on purpose, never second
  -- guessed by what is in the sockets.
  if not profiles [index] or not own [index] then
    return true
  end
  if not present [index] then
    return false
  end
  for _, in_profiles in ipairs (plugged) do
    if not in_profiles [index] then
      return false
    end
  end
  return true
end

SimpleEventHook {
  name = "prismos/find-plugged-profile",
  before = "device/find-stored-profile",
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "select-profile" },
    },
  },
  execute = function (event)
    if event:get_data ("selected-profile") then
      return
    end
    local device = event:get_subject ()
    if device.properties ["device.api"] ~= "alsa" then
      return
    end

    local profiles = {}
    local by_name = {}
    for p in device:iterate_params ("EnumProfile") do
      local profile = cutils.parseParam (p, "EnumProfile")
      if profile then
        by_name [profile.name] = profile
        if profile.name ~= "off" and profile.name ~= "pro-audio" then
          profiles [profile.index] = profile
        end
      end
    end

    -- For each profile: whether it has outputs of its own, and whether any
    -- of them is there now. A card is split when an output with a socket
    -- (one that can say yes or no) belongs to only some of those profiles.
    local own = {}
    local present = {}
    local socketed = {}
    local plugged = {}
    for p in device:iterate_params ("EnumRoute") do
      local route = cutils.parseParam (p, "EnumRoute")
      if route and route.direction == "Output" and route.profiles and not external (route) then
        local in_profiles = {}
        for _, index in ipairs (route.profiles) do
          if profiles [index] then
            own [index] = true
            in_profiles [index] = true
            if route.available ~= "no" then
              present [index] = true
            end
          end
        end
        if route.available == "yes" or route.available == "no" then
          table.insert (socketed, in_profiles)
        end
        if route.available == "yes" then
          table.insert (plugged, in_profiles)
        end
      end
    end

    if next (present) == nil then
      local picked = stored_profile (device, by_name, true)
      if picked and own [picked.index] then
        log:info (device, string.format ("Prism OS: keeping profile '%s', picked last, though its sockets say nothing is plugged in", picked.name))
        event:set_data ("selected-profile", picked)
        return
      end
    end

    local split = false
    for _, in_profiles in ipairs (socketed) do
      for index in pairs (own) do
        if not in_profiles [index] then
          split = true
        end
      end
    end
    if not split then
      return
    end

    local stored = stored_profile (device, by_name)
    if stored and holds (stored, profiles, own, present, plugged) then
      log:info (device, string.format ("Prism OS: keeping profile '%s', picked last", stored.name))
      return
    end

    local best = nil
    for index, profile in pairs (profiles) do
      if present [index] and profile.available ~= "no"
          and (best == nil or profile.priority > best.priority) then
        best = profile
      end
    end
    if best then
      log:info (device, string.format ("Prism OS: profile '%s', whose own outputs are there", best.name))
      event:set_data ("selected-profile", best)
    end
  end
}:register ()

-- What each card's socketed outputs said last time, to tell a plug or
-- unplug from any other change to its outputs (volume, a route picked).
local sockets = {}

local function socket_state (device)
  local state = {}
  for p in device:iterate_params ("EnumRoute") do
    local route = cutils.parseParam (p, "EnumRoute")
    if route and route.direction == "Output" and not external (route)
        and (route.available == "yes" or route.available == "no") then
      table.insert (state, (route.name or "") .. "=" .. route.available)
    end
  end
  table.sort (state)
  return table.concat (state, ",")
end

SimpleEventHook {
  name = "prismos/replug-select-profile",
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "device-params-changed" },
      Constraint { "event.subject.param-id", "c", "EnumRoute" },
    },
  },
  execute = function (event)
    local device = event:get_subject ()
    if device.properties ["device.api"] ~= "alsa" then
      return
    end
    local id = device ["bound-id"]
    local state = socket_state (device)
    local before = sockets [id]
    sockets [id] = state
    if before ~= nil and before ~= state then
      log:info (device, "Prism OS: a socket changed, choosing the profile again")
      event:get_source ():call ("push-event", "select-profile", device, nil)
    end
  end
}:register ()
