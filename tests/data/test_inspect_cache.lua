local Assert = require("tests.helpers.assert")
local Wow = require("tests.helpers.wow")

local W

local function setup(options)
  W = Wow.Install()
  _G.C_PaperDollInfo = {
    GetInspectItemLevel = function(unit)
      return W.units[unit] and W.units[unit].ilvl
    end,
  }
  _G.GetInspectSpecialization = function(unit)
    return W.units[unit] and W.units[unit].specID or 0
  end
  _G.GetSpecializationInfoByID = function() end
  package.loaded["Core.FlavorCompat"] = nil
  package.loaded["Data.InspectCache"] = nil
  local InspectCache = require("MouseOverTooltip.Data.InspectCache")
  options = options or {}
  local ready = {}
  InspectCache.Configure({
    skipInCombat = function()
      return options.skipInCombat ~= false
    end,
    onReady = function(guid)
      table.insert(ready, guid)
    end,
    wantsPvp = function()
      return options.wantsPvp == true
    end,
    readPvp = options.readPvp,
    wantsItemLevel = function()
      return options.wantsItemLevel ~= false
    end,
    wantsSpec = function()
      return options.wantsSpec ~= false
    end,
  })
  W.units.mouseover = { name = "Bob", guid = "Player-1", isPlayer = true, ilvl = 639, specID = 64 }
  return InspectCache, ready
end

local function inspectFrame()
  for _, frame in ipairs(W.frames) do
    if frame.scripts.OnEvent then
      return frame
    end
  end
end

-- Hover, then let the hover-pause timer fire so the inspect goes out.
local function hoverAndWait(InspectCache, unit, guid)
  InspectCache.Request(unit, guid)
  W.RunTimers()
end

local function test_request_inspects_and_caches_on_ready()
  local InspectCache, ready = setup()
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  Assert.equal(W.lastInspect, "mouseover")
  local frame = inspectFrame()
  Assert.equal(frame.events.INSPECT_READY, true, "registered while pending")
  frame:FireEvent("INSPECT_READY", "Player-1")
  Assert.equal(frame.events.INSPECT_READY, nil, "unregistered after data")
  Assert.equal(W.calls.ClearInspectPlayer, 1)
  local entry = InspectCache.Get("Player-1")
  Assert.equal(entry.ilvl, 639)
  Assert.equal(entry.specID, 64)
  Assert.equal(ready[1], "Player-1")
end

local function test_event_not_registered_until_first_request()
  setup()
  Assert.equal(inspectFrame(), nil)
end

local function test_fresh_cache_skips_notify_inspect()
  local InspectCache = setup()
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  inspectFrame():FireEvent("INSPECT_READY", "Player-1")
  W.now = W.now + 10
  InspectCache.Request("mouseover", "Player-1")
  Assert.equal(W.calls.NotifyInspect, 1)
end

local function test_expired_entry_is_reinspected()
  local InspectCache = setup()
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  inspectFrame():FireEvent("INSPECT_READY", "Player-1")
  W.now = W.now + 301
  Assert.equal(InspectCache.Get("Player-1"), nil)
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  Assert.equal(W.calls.NotifyInspect, 2)
end

local function test_requests_inside_throttle_are_queued_on_a_timer()
  local InspectCache = setup()
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  inspectFrame():FireEvent("INSPECT_READY", "Player-1")
  W.units.mouseover = { name = "Amy", guid = "Player-2", isPlayer = true, ilvl = 600 }
  W.now = W.now + 0.5
  InspectCache.Request("mouseover", "Player-2")
  Assert.equal(W.calls.NotifyInspect, 1, "throttled")
  W.RunTimers()
  Assert.equal(W.calls.NotifyInspect, 2, "sent when throttle passes")
end

local function test_queued_request_dropped_when_unit_changed()
  local InspectCache = setup()
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  inspectFrame():FireEvent("INSPECT_READY", "Player-1")
  W.units.mouseover = { name = "Amy", guid = "Player-2", isPlayer = true }
  InspectCache.Request("mouseover", "Player-2")
  W.units.mouseover = nil
  W.RunTimers()
  Assert.equal(W.calls.NotifyInspect, 1)
end

local function test_combat_skip_follows_setting()
  local InspectCache = setup()
  W.inCombat = true
  InspectCache.Request("mouseover", "Player-1")
  Assert.equal(W.calls.NotifyInspect, nil, "skipped in combat")

  InspectCache = setup({ skipInCombat = false })
  W.inCombat = true
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  Assert.equal(W.calls.NotifyInspect, 1, "setting off inspects in combat")
end

local function test_queued_request_dropped_when_combat_starts()
  local InspectCache, ready = setup()
  InspectCache.Request("mouseover", "Player-1")
  W.inCombat = true
  W.RunTimers()
  Assert.equal(W.calls.NotifyInspect, nil, "not sent after the pull")
  Assert.equal(ready[1], "Player-1", "dropped request still reports ready")
end

local function test_timeout_unregisters_event()
  local InspectCache = setup()
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  W.now = W.now + 5
  W.RunTimers()
  Assert.equal(inspectFrame().events.INSPECT_READY, nil)
end

local INSPECT_TIMEOUT = 3

local function takeTimer(delay)
  for i, timer in ipairs(W.timers) do
    if timer.delay == delay then
      return table.remove(W.timers, i)
    end
  end
end

-- The timer clock and the frame clock can disagree by a hair; the request's
-- own timeout must still end it.
local function test_timeout_finishes_even_when_clock_reads_early()
  local InspectCache, ready = setup()
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  local timeout = takeTimer(INSPECT_TIMEOUT)
  W.now = W.now + INSPECT_TIMEOUT - 0.001
  timeout.fn()
  Assert.equal(inspectFrame().events.INSPECT_READY, nil, "unregistered")
  Assert.equal(ready[1], "Player-1", "tooltip rebuilt")
  Assert.equal(InspectCache.IsPending("Player-1"), false)
end

local function test_stale_timeout_does_not_finish_newer_request()
  local InspectCache = setup()
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  local staleTimeout = takeTimer(INSPECT_TIMEOUT)
  inspectFrame():FireEvent("INSPECT_READY", "Player-1")
  W.units.mouseover = { name = "Amy", guid = "Player-2", isPlayer = true }
  W.now = W.now + 1.5
  hoverAndWait(InspectCache, "mouseover", "Player-2")
  Assert.equal(W.calls.NotifyInspect, 2)
  staleTimeout.fn()
  Assert.equal(InspectCache.IsPending("Player-2"), true, "newer request still in flight")
  Assert.equal(inspectFrame().events.INSPECT_READY, true, "still waiting for the newer one")
end

local function test_pending_from_hover_until_data_arrives()
  local InspectCache = setup()
  InspectCache.Request("mouseover", "Player-1")
  Assert.equal(InspectCache.IsPending("Player-1"), true, "queued")
  W.RunTimers()
  Assert.equal(InspectCache.IsPending("Player-1"), true, "in flight")
  inspectFrame():FireEvent("INSPECT_READY", "Player-1")
  Assert.equal(InspectCache.IsPending("Player-1"), false)
end

local function test_timeout_refreshes_and_does_not_retry_same_player()
  local InspectCache, ready = setup()
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  W.now = W.now + 5
  W.RunTimers()
  Assert.equal(ready[1], "Player-1", "tooltip rebuilt without the placeholder")
  InspectCache.Request("mouseover", "Player-1")
  Assert.equal(InspectCache.IsPending("Player-1"), false, "no retry loop while hovering")
end

local function test_hovering_another_player_allows_retry_after_timeout()
  local InspectCache = setup()
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  W.now = W.now + 5
  W.RunTimers()
  W.units.target = { name = "Amy", guid = "Player-2", isPlayer = true }
  InspectCache.Request("target", "Player-2")
  InspectCache.Request("mouseover", "Player-1")
  Assert.equal(InspectCache.IsPending("Player-1"), true)
end

-- Gear data often isn't loaded yet at INSPECT_READY, so the item level reads 0.
local function test_zero_item_level_keeps_spec_and_pvp()
  local InspectCache, ready = setup({
    wantsItemLevel = true,
    wantsPvp = true,
    readPvp = function()
      return 2100, "3v3"
    end,
  })
  W.units.mouseover.ilvl = 0
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  inspectFrame():FireEvent("INSPECT_READY", "Player-1")
  local entry = InspectCache.Get("Player-1")
  Assert.equal(entry.ilvl, nil)
  Assert.equal(entry.specID, 64)
  Assert.equal(entry.pvpRating, 2100)
  Assert.equal(ready[1], "Player-1", "onReady fired")
end

local function test_zero_item_level_is_retried_on_a_later_hover()
  local InspectCache = setup({ wantsItemLevel = true })
  W.units.mouseover.ilvl = 0
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  inspectFrame():FireEvent("INSPECT_READY", "Player-1")
  InspectCache.Request("mouseover", "Player-1")
  Assert.equal(InspectCache.IsPending("Player-1"), false, "no retry loop while hovering")
  W.units.target = { name = "Amy", guid = "Player-2", isPlayer = true }
  InspectCache.Request("target", "Player-2")
  InspectCache.Request("mouseover", "Player-1")
  Assert.equal(InspectCache.IsPending("Player-1"), true, "retried on a later hover")
end

local function test_zero_item_level_is_retried_after_hovering_a_cached_player()
  local InspectCache = setup({ wantsItemLevel = true })
  W.units.target = { name = "Amy", guid = "Player-2", isPlayer = true, ilvl = 600 }
  hoverAndWait(InspectCache, "target", "Player-2")
  inspectFrame():FireEvent("INSPECT_READY", "Player-2")
  W.units.mouseover.ilvl = 0
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  inspectFrame():FireEvent("INSPECT_READY", "Player-1")
  InspectCache.Request("target", "Player-2")
  InspectCache.Request("mouseover", "Player-1")
  Assert.equal(InspectCache.IsPending("Player-1"), true)
end

local function test_zero_item_level_still_caches_spec_when_item_level_off()
  local InspectCache = setup({ wantsItemLevel = false })
  W.units.mouseover.ilvl = 0
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  inspectFrame():FireEvent("INSPECT_READY", "Player-1")
  Assert.equal(InspectCache.Get("Player-1").specID, 64)
end

local function test_dropped_request_refreshes_tooltip()
  local InspectCache, ready = setup()
  InspectCache.Request("mouseover", "Player-1")
  W.units.mouseover.isPlayer = false
  W.RunTimers()
  Assert.equal(W.calls.NotifyInspect, nil)
  Assert.equal(ready[1], "Player-1")
end

local function test_other_inspects_are_ignored()
  local InspectCache = setup()
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  inspectFrame():FireEvent("INSPECT_READY", "Player-9")
  Assert.equal(InspectCache.Get("Player-9"), nil)
  Assert.equal(inspectFrame().events.INSPECT_READY, true, "still waiting for ours")
end

local function test_cache_is_capped_at_100_evicting_oldest()
  local InspectCache = setup()
  for i = 1, 101 do
    local guid = "Player-c" .. i
    W.units.mouseover = { name = "P" .. i, guid = guid, isPlayer = true, ilvl = i }
    W.now = W.now + 2
    hoverAndWait(InspectCache, "mouseover", guid)
    inspectFrame():FireEvent("INSPECT_READY", guid)
  end
  Assert.equal(InspectCache.Count(), 100)
  Assert.equal(InspectCache.Get("Player-c1"), nil, "oldest evicted")
  Assert.equal(InspectCache.Get("Player-c101").ilvl, 101)
end

local function test_pvp_read_with_inspect_data_when_wanted()
  local pvpCalls = 0
  local InspectCache = setup({
    wantsPvp = true,
    readPvp = function()
      pvpCalls = pvpCalls + 1
      return 2100, "Solo Shuffle"
    end,
  })
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  inspectFrame():FireEvent("INSPECT_READY", "Player-1")
  Assert.equal(pvpCalls, 1)
  Assert.equal(InspectCache.Get("Player-1").pvpRating, 2100)
  Assert.equal(InspectCache.Get("Player-1").pvpBracket, "Solo Shuffle")
  Assert.equal(inspectFrame().events.INSPECT_READY, nil)
end

local function test_pvp_off_never_reads_pvp()
  local pvpCalls = 0
  local InspectCache = setup({
    wantsPvp = false,
    readPvp = function()
      pvpCalls = pvpCalls + 1
    end,
  })
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  inspectFrame():FireEvent("INSPECT_READY", "Player-1")
  Assert.equal(pvpCalls, 0)
end

local function test_namespaced_inspect_specialization_preferred()
  local InspectCache = setup()
  _G.C_SpecializationInfo = {
    GetInspectSpecialization = function()
      return 250
    end,
  }
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  inspectFrame():FireEvent("INSPECT_READY", "Player-1")
  Assert.equal(InspectCache.Get("Player-1").specID, 250)
  _G.C_SpecializationInfo = nil
end

local function test_inspect_waits_for_hover_pause()
  local InspectCache = setup()
  InspectCache.Request("mouseover", "Player-1")
  Assert.equal(W.calls.NotifyInspect, nil, "not sent while the cursor may still be moving")
  W.RunTimers()
  Assert.equal(W.calls.NotifyInspect, 1)
end

local function test_sweeping_past_player_never_inspects()
  local InspectCache = setup()
  InspectCache.Request("mouseover", "Player-1")
  W.units.mouseover = nil
  W.RunTimers()
  Assert.equal(W.calls.NotifyInspect, nil)
end

local function test_repeat_hover_does_not_restart_pause()
  local InspectCache = setup()
  local start = W.now
  InspectCache.Request("mouseover", "Player-1")
  W.now = start + 0.25
  InspectCache.Request("mouseover", "Player-1")
  local timer = table.remove(W.timers, 1)
  W.now = start + 0.3
  timer.fn()
  Assert.equal(W.calls.NotifyInspect, 1, "tooltip refreshes keep the first hover time")
end

local function test_secret_guid_is_never_requested()
  setup()
  local marker = {}
  rawset(_G, "issecretvalue", function(v)
    return v == marker
  end)
  package.loaded["Core.Secret"] = nil
  package.loaded["Data.InspectCache"] = nil
  local InspectCache = require("MouseOverTooltip.Data.InspectCache")
  InspectCache.Configure({})
  InspectCache.Request("mouseover", marker)
  Assert.equal(W.calls.NotifyInspect, nil)
  rawset(_G, "issecretvalue", nil)
  package.loaded["Core.Secret"] = nil
end

-- A secret "is this me" answer must not be read as yes: inspect as usual.
local function test_secret_self_check_still_inspects()
  setup()
  local marker = {}
  rawset(_G, "issecretvalue", function(v)
    return v == marker
  end)
  rawset(_G, "UnitIsUnit", function()
    return marker
  end)
  package.loaded["Core.Secret"] = nil
  package.loaded["Data.InspectCache"] = nil
  local InspectCache = require("MouseOverTooltip.Data.InspectCache")
  InspectCache.Configure({})
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  Assert.equal(W.calls.NotifyInspect, 1)
  rawset(_G, "issecretvalue", nil)
  package.loaded["Core.Secret"] = nil
end

-- The GUID is already known clean, so hovering yourself needs no inspect even
-- when the "is this me" answer is secret.
local function test_secret_self_check_reads_self_by_guid()
  setup()
  W.units.player = W.units.mouseover
  local marker = {}
  rawset(_G, "issecretvalue", function(v)
    return v == marker
  end)
  rawset(_G, "UnitIsUnit", function()
    return marker
  end)
  package.loaded["Core.Secret"] = nil
  package.loaded["Data.InspectCache"] = nil
  local InspectCache = require("MouseOverTooltip.Data.InspectCache")
  InspectCache.Configure({})
  hoverAndWait(InspectCache, "mouseover", "Player-1")
  Assert.equal(W.calls.NotifyInspect, nil)
  rawset(_G, "issecretvalue", nil)
  package.loaded["Core.Secret"] = nil
end

-- Your own gear and spec are local reads: fresh on every hover, never cached.
local function test_self_is_read_live_without_a_cache_slot()
  local InspectCache = setup()
  W.units.player = { name = "Me", guid = "Player-me", isPlayer = true }
  local equipped, specIndex = 650, 1
  rawset(_G, "GetAverageItemLevel", function()
    return 660, equipped
  end)
  rawset(_G, "GetSpecialization", function()
    return specIndex
  end)
  rawset(_G, "GetSpecializationInfo", function(index)
    return index == 1 and 64 or 63
  end)
  InspectCache.Request("player", "Player-me")
  Assert.equal(InspectCache.Get("Player-me").ilvl, 650, "first hover")
  equipped, specIndex = 655.7, 2
  local entry = InspectCache.Get("Player-me")
  Assert.equal(entry.ilvl, 655, "gear change")
  Assert.equal(entry.specID, 63, "spec change")
  Assert.equal(InspectCache.Count(), 0, "no cache slot")
  Assert.equal(W.calls.NotifyInspect, nil)
  rawset(_G, "GetAverageItemLevel", nil)
  rawset(_G, "GetSpecialization", nil)
  rawset(_G, "GetSpecializationInfo", nil)
end

-- Counts calls to the self-read APIs; returns the counter table.
local function stubSelfApis(ilvl, specID)
  W.units.player = { name = "Me", guid = "Player-me", isPlayer = true }
  local calls = { ilvl = 0, spec = 0 }
  rawset(_G, "GetAverageItemLevel", function()
    calls.ilvl = calls.ilvl + 1
    return 660, ilvl
  end)
  rawset(_G, "GetSpecialization", function()
    calls.spec = calls.spec + 1
    return 1
  end)
  rawset(_G, "GetSpecializationInfo", function()
    return specID
  end)
  return calls
end

local function clearSelfApis()
  rawset(_G, "GetAverageItemLevel", nil)
  rawset(_G, "GetSpecialization", nil)
  rawset(_G, "GetSpecializationInfo", nil)
end

local function test_self_item_level_off_skips_its_api()
  local InspectCache = setup({ wantsItemLevel = false })
  local calls = stubSelfApis(650, 64)
  local entry = InspectCache.Get("Player-me")
  Assert.equal(calls.ilvl, 0, "GetAverageItemLevel not called")
  Assert.equal(entry.ilvl, nil)
  Assert.equal(entry.specID, 64, "spec still read")
  clearSelfApis()
end

local function test_self_spec_off_skips_its_api()
  local InspectCache = setup({ wantsSpec = false })
  local calls = stubSelfApis(650, 64)
  local entry = InspectCache.Get("Player-me")
  Assert.equal(calls.spec, 0, "GetSpecialization not called")
  Assert.equal(entry.specID, nil)
  Assert.equal(entry.ilvl, 650, "item level still read")
  clearSelfApis()
end

local function test_self_item_level_zero_never_inspects()
  local InspectCache = setup()
  stubSelfApis(0, 64)
  InspectCache.Request("player", "Player-me")
  Assert.equal(InspectCache.IsPending("Player-me"), false)
  Assert.equal(W.calls.NotifyInspect, nil)
  clearSelfApis()
end

-- A secret self value skips its line instead of erroring on compare.
local function test_secret_self_values_skip_the_lines()
  setup()
  local marker = {}
  rawset(_G, "issecretvalue", function(v)
    return v == marker
  end)
  package.loaded["Core.Secret"] = nil
  package.loaded["Data.InspectCache"] = nil
  local InspectCache = require("MouseOverTooltip.Data.InspectCache")
  local always = function()
    return true
  end
  InspectCache.Configure({ wantsItemLevel = always, wantsSpec = always })
  stubSelfApis(marker, marker)
  local entry = InspectCache.Get("Player-me")
  Assert.equal(entry.ilvl, nil, "secret item level skipped")
  Assert.equal(entry.specID, nil, "secret spec skipped")
  clearSelfApis()
  rawset(_G, "issecretvalue", nil)
  package.loaded["Core.Secret"] = nil
end

return function()
  test_self_is_read_live_without_a_cache_slot()
  test_self_item_level_off_skips_its_api()
  test_self_spec_off_skips_its_api()
  test_self_item_level_zero_never_inspects()
  test_secret_self_values_skip_the_lines()
  test_event_not_registered_until_first_request()
  test_request_inspects_and_caches_on_ready()
  test_fresh_cache_skips_notify_inspect()
  test_expired_entry_is_reinspected()
  test_requests_inside_throttle_are_queued_on_a_timer()
  test_queued_request_dropped_when_unit_changed()
  test_combat_skip_follows_setting()
  test_queued_request_dropped_when_combat_starts()
  test_timeout_unregisters_event()
  test_timeout_finishes_even_when_clock_reads_early()
  test_stale_timeout_does_not_finish_newer_request()
  test_pending_from_hover_until_data_arrives()
  test_timeout_refreshes_and_does_not_retry_same_player()
  test_hovering_another_player_allows_retry_after_timeout()
  test_zero_item_level_keeps_spec_and_pvp()
  test_zero_item_level_is_retried_on_a_later_hover()
  test_zero_item_level_is_retried_after_hovering_a_cached_player()
  test_zero_item_level_still_caches_spec_when_item_level_off()
  test_dropped_request_refreshes_tooltip()
  test_other_inspects_are_ignored()
  test_cache_is_capped_at_100_evicting_oldest()
  test_pvp_read_with_inspect_data_when_wanted()
  test_pvp_off_never_reads_pvp()
  test_namespaced_inspect_specialization_preferred()
  test_inspect_waits_for_hover_pause()
  test_sweeping_past_player_never_inspects()
  test_repeat_hover_does_not_restart_pause()
  test_secret_guid_is_never_requested()
  test_secret_self_check_still_inspects()
  test_secret_self_check_reads_self_by_guid()
end
