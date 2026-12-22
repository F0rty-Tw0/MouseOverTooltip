local Assert = require("tests.helpers.assert")
local Wow = require("tests.helpers.wow")
local W = Wow.Install()

-- A secret width is a table: arithmetic on it throws, like the real thing.
local SECRET = {}
rawset(_G, "issecretvalue", function(value)
  return value == SECRET
end)

_G.GameTooltip_SetDefaultAnchor = function(tooltip, parent)
  tooltip:SetOwner(parent, "ANCHOR_NONE")
end
local Anchor = require("MouseOverTooltip.Tooltip.Anchor")

local BLIZZARD_ANCHOR, CENTERED, SIDE = "ANCHOR_NONE", "ANCHOR_CURSOR", "ANCHOR_CURSOR_RIGHT"

local function hover(keys, width)
  local db = { followCursor = true, cursorOffsetX = 20, cursorOffsetY = 5 }
  for key, value in pairs(keys) do
    db[key] = value
  end
  W.tooltip.width = width or 100
  Anchor.Install(db)
  _G.GameTooltip_SetDefaultAnchor(W.tooltip, _G.UIParent)
  return W.tooltip
end

local function resize(width)
  W.tooltip.width = width
  W.tooltip:Fire("OnSizeChanged", width, 50)
end

-- Must run first: the hooks stay installed once any other case needs them.
local function test_grow_right_starts_at_cursor_without_hooks()
  local tip = hover({ growSide = true, cursorOffsetX = 0, cursorOffsetY = 0 })
  Assert.equal(tip.anchor, SIDE)
  Assert.equal(tip.offsetX, 0)
  Assert.equal(tip.offsetY, 0)
  Assert.equal(tip.hooks.OnSizeChanged, nil)
end

local function test_grow_right_applies_offsets_from_its_corner()
  local tip = hover({ growSide = true })
  Assert.equal(tip.offsetX, 20)
  Assert.equal(tip.offsetY, 5)
end

local function test_grow_right_works_with_secret_width()
  local tip = hover({ growSide = true }, SECRET)
  Assert.equal(tip.anchor, SIDE)
  Assert.equal(tip.offsetX, 20)
end

local function test_grow_left_ends_at_cursor()
  local tip = hover({ growSide = true, growLeft = true, cursorOffsetX = 0, cursorOffsetY = 0 })
  Assert.equal(tip.anchor, SIDE)
  Assert.equal(tip.offsetX, -100)
  Assert.equal(tip.offsetY, 0)
end

local function test_grow_left_keeps_right_edge_on_resize()
  local tip = hover({ growSide = true, growLeft = true })
  Assert.equal(tip.offsetX, -80)
  resize(300)
  Assert.equal(tip.offsetX, -280)
  Assert.equal(tip.offsetY, 5)
end

local function test_grow_left_with_secret_width_falls_back_to_centered()
  Assert.equal(hover({ growSide = true, growLeft = true }, SECRET).anchor, CENTERED)
end

local function test_grow_left_alone_changes_nothing()
  local tip = hover({ growLeft = true })
  Assert.equal(tip.anchor, SIDE)
  Assert.equal(tip.offsetX, -30)
end

-- The resize hook from the first hover must not shift the second one.
local function test_grow_right_after_grow_left_ignores_resize()
  hover({ growSide = true, growLeft = true })
  local tip = hover({ growSide = true })
  resize(300)
  Assert.equal(tip.offsetX, 20)
end

local function test_corner_after_grow_left_ignores_resize()
  hover({ growSide = true, growLeft = true })
  local tip = hover({ growSide = true, growLeft = true, holdToFollow = true })
  resize(300)
  Assert.equal(tip.anchor, BLIZZARD_ANCHOR)
  Assert.equal(tip.offsetX, nil)
end

return function()
  test_grow_right_starts_at_cursor_without_hooks()
  test_grow_right_applies_offsets_from_its_corner()
  test_grow_right_works_with_secret_width()
  test_grow_left_ends_at_cursor()
  test_grow_left_keeps_right_edge_on_resize()
  test_grow_left_with_secret_width_falls_back_to_centered()
  test_grow_left_alone_changes_nothing()
  test_grow_right_after_grow_left_ignores_resize()
  test_corner_after_grow_left_ignores_resize()
end
