# Changelog

Player-friendly release notes for Mouseover Tooltip. This file covers the current 1.x series; older series live in [archive/changelog/](archive/changelog/).

All releases: **1.1.x (current)** · [1.0.x](archive/changelog/1.0.md) · [0.1.x](archive/changelog/0.1.md)

## [Unreleased]

- New option "Grow to one side": the tooltip grows right from your cursor instead of from its center, so long names don't cover the cursor. Turn on "Grow left instead of right" to flip it; growing left can be less exact in some fights, where the game hides the tooltip's size.
- New option "Screen corner in combat": the tooltip follows your cursor as usual, but stays in its normal screen spot while you fight.
- New option "Only while holding Ctrl": the tooltip stays in its normal screen spot unless you hold Ctrl as you hover.
- The X and Y offset sliders now go up to 200 pixels instead of 100.

## [1.1.8] - 2026-12-10

- Fixed: a player whose gear hadn't loaded yet could show no item level for up to 5 minutes. Hover another player and back to try again.

## [1.1.7] - 2026-12-03

- Updated for the latest World of Warcraft patch (interface 120105 → 120107).

## [1.1.6] - 2026-12-01

- Fixed: hovering yourself now shows your item level and spec right away, and shows changed gear or spec the next time you hover yourself.

## [1.1.5] - 2026-11-21

- Fixed: possible Lua errors in combat when a player's item level and spec finished loading mid-fight. In combat, they now show the next time you hover that player.
- Fixed: "Skip inspect in combat" now also stops an inspect started just before the pull.

## [1.1.4] - 2026-11-18

- Fixed: item level, spec and PvP rating could stop loading for the rest of the session after a player's details failed to arrive, until you reloaded the UI.

## [1.1.3] - 2026-11-15

- Fixed: with "Hide unit frames in combat" on, hovering your player or party frame in combat still showed the tooltip.

## [1.1.2] - 2026-11-13

- Fixed: after hovering a player, spell and talent tooltips could cut their description short with "..." instead of wrapping onto more lines.
- Fixed: the Mythic+ rating could stay missing for players outside your group when item level, spec and PvP rating were all turned off.

## [1.1.1] - 2026-11-12

- Fixed: a long mount source (where the mount comes from) could stretch the tooltip very wide instead of wrapping onto more lines.

## [1.1.0] - 2026-11-10

- Fixed: with health text on, hovering someone in Mythic+ right after hovering a party or target frame could show that frame's health numbers instead.
