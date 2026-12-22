local Assert = require("tests.helpers.assert")
local Defaults = require("MouseOverTooltip.Settings.Defaults")
local FlavorCompat = require("MouseOverTooltip.Core.FlavorCompat")

local MAX_HINT = 90
-- Labels sit in a fixed 250 px box on a fixed 22 px row; a longer label wraps
-- onto the next row in game. 32 is the longest seen on one line.
local MAX_LABEL = 32

-- Every setting: { default, min, max, requires }. Guards saved-setting compatibility:
-- saved settings carry over only while these stay identical.
local SNAPSHOT = {
  colorName = { true },
  showGuild = { true },
  showLevel = { true },
  showRace = { true },
  showClass = { true },
  showFaction = { true },
  showItemLevel = { true, nil, nil, "hasItemLevel" },
  showMythicPlus = { true, nil, nil, "hasMythicPlus" },
  showSpec = { false, nil, nil, "hasSpec" },
  showPvpRating = { false, nil, nil, "hasPvpRating" },
  showRealmStatus = { false },
  showTitle = { false },
  highlightMyGuild = { false },
  showFriend = { false },
  showTarget = { false },
  showTargetedBy = { false },
  showMount = { true, nil, nil, "hasMountJournal" },
  showMountIcon = { false, nil, nil, "hasMountJournal" },
  showMountSource = { false, nil, nil, "hasMountJournal" },
  mountOnlyUncollected = { false, nil, nil, "hasMountJournal" },
  showQuest = { true },
  showClassification = { false },
  showEnemyForces = { false, nil, nil, "hasMythicPlus" },
  grayTapped = { false },
  showReaction = { false },
  showPetOwner = { false },
  followCursor = { true },
  cursorOffsetX = { 0, -200, 200 },
  cursorOffsetY = { 0, -200, 200 },
  growSide = { false },
  growLeft = { false },
  holdToFollow = { false },
  cornerInCombat = { false },
  tooltipScale = { 100, 50, 200 },
  healthText = { false },
  hideHealthBar = { false },
  showRaidIcon = { false },
  showDeadTag = { false },
  classBorder = { false },
  rareBorder = { false },
  itemQualityBorder = { false },
  hideWorldInCombat = { false },
  hideFramesInCombat = { false },
  blizzardWorldInCombat = { false },
  blizzardFramesInCombat = { false },
  shiftShowsHidden = { true },
  skipInspectInCombat = { true },
  minimapButton = { true },
}

-- Every setting that carries a foreverDefault, and its WoW: Forever value.
local FOREVER = { showClassification = true, grayTapped = true, showItemLevel = false, rareBorder = true }

local function count(t)
  local total = 0
  for _ in pairs(t) do
    total = total + 1
  end
  return total
end

local function settings()
  local byKey, total = {}, 0
  for _, entry in ipairs(Defaults.list) do
    if entry.key then
      byKey[entry.key] = entry
      total = total + 1
    end
  end
  return byKey, total
end

local function test_first_entry_is_a_tab()
  Assert.equal(type(Defaults.list[1].tab), "string")
end

local function test_tabs_in_order()
  local names = {}
  for _, entry in ipairs(Defaults.list) do
    if entry.tab then
      names[#names + 1] = entry.tab
    end
  end
  Assert.equal(table.concat(names, ","), "General,Players,NPCs,Look,Combat")
end

local function test_every_setting_has_a_short_hint()
  for _, entry in ipairs(Defaults.list) do
    if entry.key then
      Assert.equal(type(entry.hint), "string", entry.key)
      Assert.equal(#entry.hint > 0 and #entry.hint <= MAX_HINT, true, entry.key .. " hint length " .. #entry.hint)
    end
  end
end

local function test_every_label_fits_one_row()
  for _, entry in ipairs(Defaults.list) do
    if entry.key then
      Assert.equal(#entry.label <= MAX_LABEL, true, entry.key .. " label length " .. #entry.label)
    end
  end
end

local function test_parent_is_earlier_checkbox_in_same_tab_and_not_a_child()
  local seen = {}
  for _, entry in ipairs(Defaults.list) do
    if entry.tab then
      seen = {}
    elseif entry.key then
      local parent = entry.parent and seen[entry.parent]
      if entry.parent then
        Assert.equal(parent ~= nil, true, entry.key .. " parent listed earlier in its tab")
        Assert.equal(parent.min, nil, entry.key .. " parent is a checkbox")
        Assert.equal(parent.parent, nil, entry.key .. " parent is not a child")
      end
      seen[entry.key] = entry
    end
  end
end

local function test_child_requires_matches_parent()
  local byKey = settings()
  for key, entry in pairs(byKey) do
    if entry.parent then
      Assert.equal(entry.requires, byKey[entry.parent].requires, key)
    end
  end
end

local function test_keys_and_defaults_unchanged()
  local byKey, total = settings()
  Assert.equal(total, count(SNAPSHOT))
  for key, entry in pairs(byKey) do
    local expected = SNAPSHOT[key]
    Assert.equal(expected ~= nil, true, key .. " is a known setting")
    Assert.equal(entry.default, expected[1], key .. " default")
    Assert.equal(entry.min, expected[2], key .. " min")
    Assert.equal(entry.max, expected[3], key .. " max")
    Assert.equal(entry.requires, expected[4], key .. " requires")
  end
end

local function test_forever_defaults_unchanged()
  local seen = 0
  for _, entry in ipairs(Defaults.list) do
    if entry.foreverDefault ~= nil then
      seen = seen + 1
      Assert.equal(entry.foreverDefault, FOREVER[entry.key], entry.key .. " foreverDefault")
    end
  end
  Assert.equal(seen, count(FOREVER))
end

local function valueOnFlavor(entry, isForever)
  local previous = FlavorCompat.isForever
  FlavorCompat.isForever = isForever
  local value = Defaults.Value(entry)
  FlavorCompat.isForever = previous
  return value
end

local function test_value_prefers_forever_default_on_forever()
  local entry = { default = false, foreverDefault = true }
  Assert.equal(valueOnFlavor(entry, true), true)
  Assert.equal(valueOnFlavor(entry, false), false)
end

local function test_value_keeps_false_forever_override()
  local entry = { default = true, foreverDefault = false }
  Assert.equal(valueOnFlavor(entry, true), false)
  Assert.equal(valueOnFlavor({ default = true }, true), true)
end

return function()
  test_forever_defaults_unchanged()
  test_value_prefers_forever_default_on_forever()
  test_value_keeps_false_forever_override()
  test_first_entry_is_a_tab()
  test_tabs_in_order()
  test_every_setting_has_a_short_hint()
  test_every_label_fits_one_row()
  test_parent_is_earlier_checkbox_in_same_tab_and_not_a_child()
  test_child_requires_matches_parent()
  test_keys_and_defaults_unchanged()
end
